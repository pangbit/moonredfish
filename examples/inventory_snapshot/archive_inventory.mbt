///|
fn archive_path(uri : String) -> String {
  let end = uri.find("?").unwrap_or(uri.length())
  guard end <= 512 else { return "(unavailable URI)" }
  let path = uri[:end].to_owned()
  if path.iter().any(c => c > '~') {
    return "(unavailable URI)"
  }
  ignore(@moonredfish.parse_resource(path, Json::empty_object())) catch {
    _ => return "(unavailable URI)"
  }
  path
}

///|
fn archive_enum(
  field : @moonredfish.Field[String],
  allowed : Array[String],
) -> ArchiveField {
  if field is Value(value) && !allowed.contains(value) {
    archive_field_state("unrecognized", "unrecognized")
  } else {
    archive_field(field, Json::string)
  }
}

///|
fn archive_health(
  status : @moonredfish.Field[@moonredfish.Health],
  rollup~ : Bool = false,
) -> ArchiveField {
  match status {
    Value(value) =>
      archive_enum(if rollup { value.health_rollup } else { value.health }, [
        "OK", "Warning", "Critical",
      ])
    Missing => archive_field_state("not reported", "missing")
    Null => archive_field_state("null", "null")
  }
}

///|
fn[T] archive_items(
  report : ArchiveReport,
  scope : ArchiveScope,
  result : @moonredfish.TypedCollection[T],
  page_failure_key~ : String? = None,
) -> Array[T] {
  for uri, error in result.failures {
    // The reader also records page failures under the initial collection URI.
    // If the entire read later timed out, keep that separate warning visible.
    if page_failure_key == Some(uri) &&
      !(error is @moonredfish.OperationTimeout) {
      continue
    }
    let shown = archive_path(uri)
    let (reason, text) = match error {
      @moonredfish.HttpStatus(404) =>
        ("not_captured", "not captured in this snapshot")
      _ => ("unreadable", "unreadable")
    }
    let location = if error is @moonredfish.OperationTimeout || uri.is_empty() {
      "operation"
    } else {
      "member"
    }
    report.diagnostic(
      scope,
      "\{scope.text()} incomplete \{shown}: \{text}",
      location,
      reason,
      uri=shown,
    )
  }
  result.items.value().unwrap_or([])
}

///|
async fn[T] archive_children(
  report : ArchiveReport,
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  link : String,
  kind : String,
  decode : (@moonredfish.Resource) -> T raise @moonredfish.RedfishError,
) -> Array[T] {
  let scope = ArchiveScope::{ kind, owner: archive_path(owner.uri), }
  let collection = owner.link(link) catch {
    _ => {
      report.diagnostic(
        scope,
        "\{scope.text()} incomplete: unreadable collection link",
        "collection_link",
        "unreadable",
      )
      return []
    }
  }
  guard collection is Some(uri) else {
    report.diagnostic(
      scope,
      "\{scope.text()}: collection not declared in this archive",
      "collection_link",
      "not_declared",
    )
    return []
  }
  let (result, diagnostic) = client.get_collection_objects_with_page_diagnostic(
    uri, decode,
  )
  if diagnostic is Some(failure) {
    let shown = failure.path.unwrap_or("(unavailable URI)")
    let (reason, text) = match failure.reason {
      "HTTP 404" => ("not_captured", "not captured in this snapshot")
      "page limit" => ("page_limit", failure.reason)
      "member limit" => ("member_limit", failure.reason)
      "total response too large" => ("response_limit", failure.reason)
      _ => ("unreadable", "unreadable")
    }
    report.diagnostic(
      scope,
      "\{scope.text()} page \{failure.page_number} incomplete \{shown}: \{text}",
      "page",
      reason,
      uri=shown,
      page=Some(failure.page_number),
    )
    archive_items(report, scope, result, page_failure_key=collection)
  } else {
    archive_items(report, scope, result)
  }
}

///|
async fn archive_drive_role(
  report : ArchiveReport,
  volume : @moonredfish.Volume,
  link : String,
  role : String,
  read : async () -> @moonredfish.TypedCollection[@moonredfish.Drive],
) -> Unit {
  let scope = ArchiveScope::{
    kind: role,
    owner: archive_path(volume.resource.uri),
  }
  match volume.resource.json {
    { "Links": Object(links), .. } =>
      if links.get(link) is (None | Some(Null)) {
        report.diagnostic(
          scope,
          "\{scope.text()}: role not declared in this archive",
          "drive_role",
          "not_declared",
        )
        return
      }
    { "Links": Null, .. } => {
      report.diagnostic(
        scope,
        "\{scope.text()}: role not declared in this archive",
        "drive_role",
        "not_declared",
      )
      return
    }
    { "Links": _, .. } => ()
    _ => {
      report.diagnostic(
        scope,
        "\{scope.text()}: role not declared in this archive",
        "drive_role",
        "not_declared",
      )
      return
    }
  }
  let result = read() catch {
    _ => {
      report.diagnostic(
        scope,
        "\{scope.text()} incomplete: unreadable drive declarations",
        "drive_role",
        "unreadable",
      )
      return
    }
  }
  for drive in archive_items(report, scope, result) {
    let uri = archive_path(drive.resource.uri)
    let blocks = archive_bytes(drive.block_size_bytes()) catch {
      _ => report.unreadable_field()
    }
    let capacity = archive_bytes(
      drive.resource.drive_measurements().capacity_bytes_exact(),
    ) catch {
      _ => report.unreadable_field()
    }
    report.row(
      "\{scope.text()} \{uri} capacity_bytes=\{capacity.text} block_bytes=\{blocks.text}",
      {
        "record": "volume_drive",
        "role": if link == "Drives" {
          Json::string("member")
        } else {
          Json::string("dedicated_spare")
        },
        "uri": archive_location(uri),
        "volume_uri": archive_location(scope.owner),
        "capacity_bytes": capacity.json,
        "block_bytes": blocks.json,
      },
    )
  }
}

///|
async fn archive_storage(
  report : ArchiveReport,
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  root~ : Bool = false,
) -> Unit {
  let scope = if root { "Root storage" } else { "System storage" }
  for
    storage in archive_children(
      report,
      client,
      owner,
      "Storage",
      scope,
      @moonredfish.Resource::storage,
    ) {
    let storage_uri = archive_path(storage.resource.uri)
    report.row("\{scope} \{storage_uri}", {
      "record": "storage",
      "context": if root {
        Json::string("root")
      } else {
        Json::string("system")
      },
      "uri": archive_location(storage_uri),
      "owner_uri": archive_location(archive_path(owner.uri)),
    })
    for
      volume in archive_children(
        report,
        client,
        storage.resource,
        "Volumes",
        "Volume",
        @moonredfish.Resource::volume,
      ) {
      let uri = archive_path(volume.resource.uri)
      let raid = archive_enum(volume.raid_type, [
        "RAID0", "RAID1", "RAID3", "RAID4", "RAID5", "RAID6", "RAID10", "RAID01",
        "RAID6TP", "RAID1E", "RAID50", "RAID60", "RAID00", "RAID10E", "RAID1Triple",
        "RAID10Triple", "None",
      ])
      let capacity = archive_bytes(
        volume.resource.volume_capacity_bytes_exact(),
      ) catch {
        _ => report.unreadable_field()
      }
      report.row(
        "Volume \{uri} raid=\{raid.text} capacity_bytes=\{capacity.text}",
        {
          "record": "volume",
          "uri": archive_location(uri),
          "storage_uri": archive_location(storage_uri),
          "raid": raid.json,
          "capacity_bytes": capacity.json,
        },
      )
      archive_drive_role(report, volume, "Drives", "Member drive", async fn() {
        volume.drives(client)
      })
      archive_drive_role(
        report,
        volume,
        "DedicatedSpareDrives",
        "Dedicated spare",
        async fn() { volume.dedicated_spare_drives(client) },
      )
    }
  }
}

///|
async fn print_saved_archive(path : String, json~ : Bool = false) -> Unit {
  let archive = @snapshot_archive.load(path, "Inventory") catch {
    @snapshot_archive.InputError(message) => fail(message)
    _ => fail("Inventory archive could not be read")
  }
  let client = @moonredfish.Client::from_inventory(archive.resources) catch {
    _ => fail("Inventory archive contains an invalid Redfish URI")
  }
  guard archive.resources.contains("/redfish/v1/") else {
    fail("Inventory archive does not contain the service root /redfish/v1/")
  }
  let root = client.service_root() catch {
    _ => fail("Inventory archive service root is unreadable")
  }
  let report = ArchiveReport::{
    json,
    records: [],
    incomplete: false,
    truncated: false,
  }
  report.section("Saved archive inventory (only captured, declared data)")
  report.section("CPU and DIMM inventory:")
  let systems = archive_children(
    report,
    client,
    root,
    "Systems",
    "Systems",
    @moonredfish.Resource::system_info,
  )
  for system in systems {
    for
      processor in archive_children(
        report,
        client,
        system.resource,
        "Processors",
        "CPU",
        @moonredfish.Resource::processor,
      ) {
      if processor.processor_type is Value("CPU") {
        let uri = archive_path(processor.resource.uri)
        let cores = archive_field(processor.total_cores, @json.to_json)
        report.row("CPU \{uri} cores=\{cores.text}", {
          "record": "cpu",
          "uri": archive_location(uri),
          "system_uri": archive_location(archive_path(system.resource.uri)),
          "cores": cores.json,
        })
      }
    }
    for
      memory in archive_children(
        report,
        client,
        system.resource,
        "Memory",
        "DIMM",
        @moonredfish.Resource::memory,
      ) {
      let uri = archive_path(memory.resource.uri)
      let capacity = archive_field(memory.capacity_mib, @json.to_json)
      report.row("DIMM \{uri} capacity_MiB=\{capacity.text}", {
        "record": "dimm",
        "uri": archive_location(uri),
        "system_uri": archive_location(archive_path(system.resource.uri)),
        "capacity_mib": capacity.json,
      })
    }
  }
  report.section("RAID volume and drive inventory:")
  archive_storage(report, client, root, root=true)
  for system in systems {
    archive_storage(report, client, system.resource)
  }
  report.section("Chassis health and temperature:")
  for
    chassis in archive_children(
      report,
      client,
      root,
      "Chassis",
      "Chassis",
      @moonredfish.Resource::chassis_info,
    ) {
    let chassis_uri = archive_path(chassis.resource.uri)
    let health = archive_health(chassis.status)
    let rollup = archive_health(chassis.status, rollup=true)
    report.row(
      "Chassis \{chassis_uri} health=\{health.text} rollup=\{rollup.text}",
      {
        "record": "chassis",
        "uri": archive_location(chassis_uri),
        "health": health.json,
        "rollup": rollup.json,
      },
    )
    for
      sensor in archive_children(
        report,
        client,
        chassis.resource,
        "Sensors",
        "Sensor",
        @moonredfish.Resource::sensor,
      ) {
      if sensor.reading_type is Value("Temperature") {
        let uri = archive_path(sensor.resource.uri)
        let units = archive_enum(sensor.reading_units, ["Cel"])
        let reading = archive_field(sensor.reading, @json.to_json)
        report.row(
          "Temperature \{uri} reading=\{reading.text} units=\{units.text}",
          {
            "record": "temperature",
            "uri": archive_location(uri),
            "chassis_uri": archive_location(chassis_uri),
            "reading": reading.json,
            "units": units.json,
          },
        )
      }
    }
  }
  report.finish()
}
