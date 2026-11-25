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
fn archive_enum_value(value : String, allowed : Array[String]) -> ArchiveField {
  if allowed.contains(value) {
    { text: value, json: { "state": "value", "value": Json::string(value) }, }
  } else {
    archive_field_state("unrecognized", "unrecognized")
  }
}

///|
fn archive_enum(
  field : @moonredfish.Field[String],
  allowed : Array[String],
) -> ArchiveField {
  match field {
    Value(value) => archive_enum_value(value, allowed)
    Missing => archive_field_state("not reported", "missing")
    Null => archive_field_state("null", "null")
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
  // Collect and resolve under the SDK's normal budgets, then project each
  // archived resource independently. A malformed inline member field must
  // not discard its otherwise valid collection page.
  let (result, diagnostic) = client.get_collection_objects_with_page_diagnostic(
    uri,
    resource => resource,
    require_members_array=true,
  )
  let resources = if diagnostic is Some(failure) {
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
  let items = []
  for resource in resources {
    let item = decode(resource) catch {
      _ => {
        let shown = archive_path(resource.uri)
        report.diagnostic(
          scope,
          "\{scope.text()} incomplete \{shown}: unreadable",
          "member",
          "unreadable",
          uri=shown,
        )
        continue
      }
    }
    items.push(item)
  }
  items
}

///|
priv suberror ArchiveMalformedRole

///|
fn archive_drive_uris(value : Json?) -> Array[String]? raise {
  let links = match value {
    None | Some(Null) => return None
    Some(Array(links)) => links
    _ => raise ArchiveMalformedRole
  }
  // Use the same explicit @odata.id links as the typed role readers.
  // Validate the declarations before resolving the role through the SDK.
  Some(
    links.map(link => {
      guard link is { "@odata.id": String(uri), .. } else {
        raise ArchiveMalformedRole
      }
      ignore(@moonredfish.parse_resource(uri, Json::empty_object()))
      uri
    }),
  )
}

///|
fn archive_volume_role_uris(
  volume : @moonredfish.Resource,
  key : String,
) -> Array[String]? raise {
  match volume.json {
    { "Links": Object(fields), .. } => archive_drive_uris(fields.get(key))
    { "Links": Null, .. } => None
    { "Links": _, .. } => raise ArchiveMalformedRole
    _ => None
  }
}

///|
async fn archive_drive_role(
  report : ArchiveReport,
  client : @moonredfish.Client,
  volume : @moonredfish.Resource,
  link : String,
  role : String,
) -> Unit {
  let scope = ArchiveScope::{ kind: role, owner: archive_path(volume.uri), }
  let declared = archive_volume_role_uris(volume, link) catch {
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
  guard declared is Some(paths) else {
    report.diagnostic(
      scope,
      "\{scope.text()}: role not declared in this archive",
      "drive_role",
      "not_declared",
    )
    return
  }
  let role_key = if link == "Drives" { "member" } else { "dedicated_spare" }
  archive_drive_rows(report, client, scope, paths, volume_role=Some(role_key))
}

///|
async fn archive_drive_rows(
  report : ArchiveReport,
  client : @moonredfish.Client,
  scope : ArchiveScope,
  paths : Array[String],
  volume_role~ : String? = None,
) -> Unit {
  let result = client.get_objects(paths, resource => resource)
  for resource in archive_items(report, scope, result) {
    let uri = archive_path(resource.uri)
    let measurements = resource.drive_measurements()
    let blocks = archive_bytes(measurements.block_size_bytes()) catch {
      _ => report.unreadable_field()
    }
    let capacity = archive_bytes(measurements.capacity_bytes_exact()) catch {
      _ => report.unreadable_field()
    }
    let kind = if volume_role is Some(_) {
      "volume_drive"
    } else {
      "storage_drive"
    }
    let record : Json = {
      "record": Json::string(kind),
      "uri": archive_location(uri),
      "capacity_bytes": capacity.json,
      "block_bytes": blocks.json,
    }
    if record is Object(fields) {
      match volume_role {
        Some(role) => {
          fields["role"] = Json::string(role)
          fields["volume_uri"] = archive_location(scope.owner)
        }
        None => fields["storage_uri"] = archive_location(scope.owner)
      }
    }
    report.row(
      "\{scope.text()} \{uri} capacity_bytes=\{capacity.text} block_bytes=\{blocks.text}",
      record,
    )
  }
}

///|
async fn archive_storage_direct_drives(
  report : ArchiveReport,
  client : @moonredfish.Client,
  storage : @moonredfish.Resource,
) -> Unit {
  let scope = ArchiveScope::{
    kind: "Storage drive",
    owner: archive_path(storage.uri),
  }
  let value = if storage.json is Object(fields) {
    fields.get("Drives")
  } else {
    None
  }
  let declared = archive_drive_uris(value) catch {
    _ => {
      report.diagnostic(
        scope,
        "\{scope.text()} incomplete: unreadable direct drive declarations",
        "direct_drives",
        "unreadable",
      )
      return
    }
  }
  guard declared is Some(paths) else {
    report.diagnostic(
      scope,
      "\{scope.text()}: direct drive list not declared in this archive",
      "direct_drives",
      "not_declared",
    )
    return
  }
  archive_drive_rows(report, client, scope, paths)
}

///|
priv enum ArchiveStorageSource {
  RootStorage
  SystemStorage
  StorageHost
}

///|
fn ArchiveStorageSource::scope(self : ArchiveStorageSource) -> String {
  match self {
    RootStorage => "Root storage"
    SystemStorage => "System storage"
    StorageHost => "Storage host storage"
  }
}

///|
fn ArchiveStorageSource::context(self : ArchiveStorageSource) -> String {
  match self {
    RootStorage => "root"
    SystemStorage => "system"
    StorageHost => "storage_host"
  }
}

///|
async fn archive_storage(
  report : ArchiveReport,
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  source : ArchiveStorageSource,
  include_direct~ : Bool = false,
) -> Unit {
  let scope = source.scope()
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
      "context": Json::string(source.context()),
      "uri": archive_location(storage_uri),
      "owner_uri": archive_location(archive_path(owner.uri)),
    })
    if include_direct {
      archive_storage_direct_drives(report, client, storage.resource)
    }
    archive_volumes(report, client, storage.resource)
  }
}

///|
async fn archive_volumes(
  report : ArchiveReport,
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  from_service~ : Bool = false,
) -> Unit {
  let scope = if from_service { "Service volume" } else { "Volume" }
  let owner_key = if from_service {
    "storage_service_uri"
  } else {
    "storage_uri"
  }
  let owner_uri = archive_path(owner.uri)
  let volumes = archive_children(report, client, owner, "Volumes", scope, resource => {
    return resource
  })
  for volume in volumes {
    let uri = archive_path(volume.uri)
    let raid = match volume.json {
      { "RAIDType": String(value), .. } =>
        archive_enum_value(value, [
          "RAID0", "RAID1", "RAID3", "RAID4", "RAID5", "RAID6", "RAID10", "RAID01",
          "RAID6TP", "RAID1E", "RAID50", "RAID60", "RAID00", "RAID10E", "RAID1Triple",
          "RAID10Triple", "None",
        ])
      { "RAIDType": Null, .. } => archive_field_state("null", "null")
      { "RAIDType": _, .. } => report.unreadable_field()
      _ => archive_field_state("not reported", "missing")
    }
    let capacity = archive_bytes(volume.volume_capacity_bytes_exact()) catch {
      _ => report.unreadable_field()
    }
    let detail : Json = {
      "record": "volume",
      "uri": archive_location(uri),
      "raid": raid.json,
      "capacity_bytes": capacity.json,
    }
    if detail is Object(fields) {
      fields[owner_key] = archive_location(owner_uri)
    }
    report.row(
      "\{scope} \{uri} raid=\{raid.text} capacity_bytes=\{capacity.text}",
      detail,
    )
    archive_drive_role(report, client, volume, "Drives", "Member drive")
    archive_drive_role(
      report, client, volume, "DedicatedSpareDrives", "Dedicated spare",
    )
  }
}

///|
async fn archive_storage_services(
  report : ArchiveReport,
  client : @moonredfish.Client,
  root : @moonredfish.Resource,
) -> Unit {
  for
    service in archive_children(
      report,
      client,
      root,
      "StorageServices",
      "Storage services",
      resource => resource,
    ) {
    let uri = archive_path(service.uri)
    report.row("Storage service \{uri}", {
      "record": "storage_service",
      "uri": archive_location(uri),
    })
    archive_volumes(report, client, service, from_service=true)
  }
}

///|
async fn archive_storage_hosts(
  report : ArchiveReport,
  client : @moonredfish.Client,
  root : @moonredfish.Resource,
  include_direct~ : Bool,
) -> Unit {
  for
    host in archive_children(
      report,
      client,
      root,
      "StorageSystems",
      "Storage hosts",
      resource => resource,
    ) {
    let uri = archive_path(host.uri)
    report.row("Storage host \{uri}", {
      "record": "storage_host",
      "uri": archive_location(uri),
    })
    archive_storage(report, client, host, StorageHost, include_direct~)
  }
}

///|
async fn archive_legacy_temperatures(
  report : ArchiveReport,
  client : @moonredfish.Client,
  chassis : @moonredfish.Resource,
) -> Unit {
  let scope = ArchiveScope::{
    kind: "Legacy thermal",
    owner: archive_path(chassis.uri),
  }
  let declared = chassis.link("Thermal") catch {
    _ => {
      report.diagnostic(
        scope,
        "\{scope.text()} incomplete: unreadable Thermal link",
        "thermal_link",
        "unreadable",
      )
      return
    }
  }
  guard declared is Some(uri) else { return }
  let thermal_uri = archive_path(uri)
  let thermal = client.get(uri).thermal() catch {
      error => {
        let (reason, text) = match error {
          @moonredfish.HttpStatus(404) =>
            ("not_captured", "not captured in this snapshot")
          _ => ("unreadable", "unreadable")
        }
        report.diagnostic(
          scope,
          "\{scope.text()} incomplete \{thermal_uri}: \{text}",
          "thermal_resource",
          reason,
          uri=thermal_uri,
        )
        return
      }
    }
  guard thermal.temperatures is Value(readings) else {
    report.diagnostic(
      scope,
      "\{scope.text()} \{thermal_uri}: temperatures not declared in this archive",
      "temperature_array",
      "not_declared",
      uri=thermal_uri,
    )
    return
  }
  // These measurements are embedded observations, not Sensor requests.
  for index, observation in readings {
    let reading = archive_field(observation.reading_celsius, @json.to_json)
    report.row(
      "Legacy temperature \{thermal_uri} entry=\{index} reading=\{reading.text} units=Cel",
      {
        "record": "legacy_temperature",
        "chassis_uri": archive_location(scope.owner),
        "thermal_uri": archive_location(thermal_uri),
        "entry_index": @json.to_json(index),
        "reading": reading.json,
        "units": { "state": "value", "value": "Cel" },
      },
    )
  }
}

///|
async fn print_saved_archive(
  path : String,
  json~ : Bool = false,
  include_direct~ : Bool = false,
  include_storage_hosts~ : Bool = false,
  include_storage_services~ : Bool = false,
) -> Bool {
  let archive = @snapshot_archive.load(path, "Inventory") catch {
    @snapshot_archive.InputError(message) => fail(message)
    _ => fail("Inventory archive could not be read")
  }
  let client = @moonredfish.Client::from_inventory(archive.replay_resources()) catch {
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
  archive_storage(report, client, root, RootStorage, include_direct~)
  for system in systems {
    archive_storage(
      report,
      client,
      system.resource,
      SystemStorage,
      include_direct~,
    )
  }
  if include_storage_hosts {
    archive_storage_hosts(report, client, root, include_direct~)
  }
  if include_storage_services {
    archive_storage_services(report, client, root)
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
    match chassis.resource.json {
      { "Sensors": Null, .. } =>
        archive_legacy_temperatures(report, client, chassis.resource)
      { "Sensors": _, .. } => ()
      _ => archive_legacy_temperatures(report, client, chassis.resource)
    }
  }
  report.finish()
  report.incomplete
}
