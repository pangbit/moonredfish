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
) -> String {
  match field {
    Value(value) => if allowed.contains(value) { value } else { "unrecognized" }
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn archive_health(
  status : @moonredfish.Field[@moonredfish.Health],
  rollup~ : Bool = false,
) -> String {
  match status {
    Value(value) =>
      archive_enum(if rollup { value.health_rollup } else { value.health }, [
        "OK", "Warning", "Critical",
      ])
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn[T] archive_items(
  scope : String,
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
    let reason = match error {
      @moonredfish.HttpStatus(404) => "not captured in this snapshot"
      _ => "unreadable"
    }
    println("\{scope} incomplete \{shown}: \{reason}")
  }
  result.items.value().unwrap_or([])
}

///|
async fn[T] archive_children(
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  link : String,
  kind : String,
  decode : (@moonredfish.Resource) -> T raise @moonredfish.RedfishError,
) -> Array[T] {
  let scope = "\{kind} under \{archive_path(owner.uri)}"
  let collection = owner.link(link) catch {
    _ => {
      println("\{scope} incomplete: unreadable collection link")
      return []
    }
  }
  guard collection is Some(uri) else {
    println("\{scope}: collection not declared in this archive")
    return []
  }
  let (result, diagnostic) = client.get_collection_objects_with_page_diagnostic(
    uri, decode,
  )
  if diagnostic is Some(failure) {
    let shown = failure.path.unwrap_or("(unavailable URI)")
    let reason = match failure.reason {
      "HTTP 404" => "not captured in this snapshot"
      "page limit" | "member limit" | "total response too large" =>
        failure.reason
      _ => "unreadable"
    }
    println(
      "\{scope} page \{failure.page_number} incomplete \{shown}: \{reason}",
    )
    archive_items(scope, result, page_failure_key=collection)
  } else {
    archive_items(scope, result)
  }
}

///|
async fn archive_drive_role(
  volume : @moonredfish.Volume,
  link : String,
  role : String,
  read : async () -> @moonredfish.TypedCollection[@moonredfish.Drive],
) -> Unit {
  let scope = "\{role} under \{archive_path(volume.resource.uri)}"
  match volume.resource.json {
    { "Links": Object(links), .. } =>
      if links.get(link) is (None | Some(Null)) {
        println("\{scope}: role not declared in this archive")
        return
      }
    { "Links": Null, .. } => {
      println("\{scope}: role not declared in this archive")
      return
    }
    { "Links": _, .. } => ()
    _ => {
      println("\{scope}: role not declared in this archive")
      return
    }
  }
  let result = read() catch {
    _ => {
      println("\{scope} incomplete: unreadable drive declarations")
      return
    }
  }
  for drive in archive_items(scope, result) {
    let uri = archive_path(drive.resource.uri)
    let blocks = reported(drive.block_size_bytes()) catch { _ => "unreadable" }
    let capacity = reported(
      drive.resource.drive_measurements().capacity_bytes_exact(),
    ) catch {
      _ => "unreadable"
    }
    println("\{scope} \{uri} capacity_bytes=\{capacity} block_bytes=\{blocks}")
  }
}

///|
async fn archive_storage(
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  scope : String,
) -> Unit {
  for
    storage in archive_children(
      client,
      owner,
      "Storage",
      scope,
      @moonredfish.Resource::storage,
    ) {
    println("\{scope} \{archive_path(storage.resource.uri)}")
    for
      volume in archive_children(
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
      let capacity = reported(volume.resource.volume_capacity_bytes_exact()) catch {
        _ => "unreadable"
      }
      println("Volume \{uri} raid=\{raid} capacity_bytes=\{capacity}")
      archive_drive_role(volume, "Drives", "Member drive", async fn() {
        volume.drives(client)
      })
      archive_drive_role(volume, "DedicatedSpareDrives", "Dedicated spare", async fn() {
        volume.dedicated_spare_drives(client)
      })
    }
  }
}

///|
async fn print_saved_archive(path : String) -> Unit {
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
  println("Saved archive inventory (only captured, declared data)")
  println("CPU and DIMM inventory:")
  let systems = archive_children(
    client,
    root,
    "Systems",
    "Systems",
    @moonredfish.Resource::system_info,
  )
  for system in systems {
    for
      processor in archive_children(
        client,
        system.resource,
        "Processors",
        "CPU",
        @moonredfish.Resource::processor,
      ) {
      if processor.processor_type is Value("CPU") {
        println(
          "CPU \{archive_path(processor.resource.uri)} cores=\{reported(processor.total_cores)}",
        )
      }
    }
    for
      memory in archive_children(
        client,
        system.resource,
        "Memory",
        "DIMM",
        @moonredfish.Resource::memory,
      ) {
      println(
        "DIMM \{archive_path(memory.resource.uri)} capacity_MiB=\{reported(memory.capacity_mib)}",
      )
    }
  }
  println("RAID volume and drive inventory:")
  archive_storage(client, root, "Root storage")
  for system in systems {
    archive_storage(client, system.resource, "System storage")
  }
  println("Chassis health and temperature:")
  for
    chassis in archive_children(
      client,
      root,
      "Chassis",
      "Chassis",
      @moonredfish.Resource::chassis_info,
    ) {
    let uri = archive_path(chassis.resource.uri)
    println(
      "Chassis \{uri} health=\{archive_health(chassis.status)} rollup=\{archive_health(chassis.status, rollup=true)}",
    )
    for
      sensor in archive_children(
        client,
        chassis.resource,
        "Sensors",
        "Sensor",
        @moonredfish.Resource::sensor,
      ) {
      if sensor.reading_type is Value("Temperature") {
        let uri = archive_path(sensor.resource.uri)
        let units = archive_enum(sensor.reading_units, ["Cel"])
        println(
          "Temperature \{uri} reading=\{reported(sensor.reading)} units=\{units}",
        )
      }
    }
  }
}
