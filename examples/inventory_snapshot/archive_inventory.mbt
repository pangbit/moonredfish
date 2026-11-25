///|
fn archive_path(uri : String) -> String {
  let path = uri.split("?").to_array()[0].to_owned()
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
  archive : @snapshot_archive.SnapshotArchive,
  scope : String,
  collection : String?,
  result : @moonredfish.TypedCollection[T],
) -> Array[T] {
  for uri, error in result.failures {
    let shown = archive_path(uri)
    let reason = match error {
      @moonredfish.HttpStatus(404) =>
        if collection == Some(uri) && archive.resources.contains(uri) {
          "a continuation page is not captured in this snapshot"
        } else {
          "not captured in this snapshot"
        }
      _ => "unreadable"
    }
    println("\{scope} incomplete \{shown}: \{reason}")
  }
  result.items.value().unwrap_or([])
}

///|
async fn[T] archive_children(
  archive : @snapshot_archive.SnapshotArchive,
  owner : @moonredfish.Resource,
  link : String,
  kind : String,
  read : async () -> @moonredfish.TypedCollection[T],
) -> Array[T] {
  let scope = "\{kind} under \{archive_path(owner.uri)}"
  let collection = owner.link(link) catch {
    _ => {
      println("\{scope} incomplete: unreadable collection link")
      return []
    }
  }
  guard collection is Some(_) else {
    println("\{scope}: collection not declared in this archive")
    return []
  }
  let result = read() catch {
    _ => {
      println("\{scope} incomplete: unreadable collection")
      return []
    }
  }
  archive_items(archive, scope, collection, result)
}

///|
async fn archive_drive_role(
  archive : @snapshot_archive.SnapshotArchive,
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
  for drive in archive_items(archive, scope, None, result) {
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
  archive : @snapshot_archive.SnapshotArchive,
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  scope : String,
  read : async () -> @moonredfish.TypedCollection[@moonredfish.Storage],
) -> Unit {
  for storage in archive_children(archive, owner, "Storage", scope, read) {
    println("\{scope} \{archive_path(storage.resource.uri)}")
    for
      volume in archive_children(
        archive,
        storage.resource,
        "Volumes",
        "Volume",
        async fn() { storage.volumes(client) },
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
      archive_drive_role(archive, volume, "Drives", "Member drive", async fn() {
        volume.drives(client)
      })
      archive_drive_role(
        archive,
        volume,
        "DedicatedSpareDrives",
        "Dedicated spare",
        async fn() { volume.dedicated_spare_drives(client) },
      )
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
  let systems = archive_children(archive, root, "Systems", "Systems", async fn() {
    client.list_systems(root)
  })
  for system in systems {
    for
      processor in archive_children(
        archive,
        system.resource,
        "Processors",
        "CPU",
        async fn() { system.processors(client) },
      ) {
      if processor.processor_type is Value("CPU") {
        println(
          "CPU \{archive_path(processor.resource.uri)} cores=\{reported(processor.total_cores)}",
        )
      }
    }
    for
      memory in archive_children(archive, system.resource, "Memory", "DIMM", async fn() {
        system.memory(client)
      }) {
      println(
        "DIMM \{archive_path(memory.resource.uri)} capacity_MiB=\{reported(memory.capacity_mib)}",
      )
    }
  }
  println("RAID volume and drive inventory:")
  archive_storage(archive, client, root, "Root storage", async fn() {
    client.list_root_storage(root)
  })
  for system in systems {
    archive_storage(archive, client, system.resource, "System storage", async fn() {
      system.storage(client)
    })
  }
  println("Chassis health and temperature:")
  for
    chassis in archive_children(archive, root, "Chassis", "Chassis", async fn() {
      client.list_chassis(root)
    }) {
    let uri = archive_path(chassis.resource.uri)
    println(
      "Chassis \{uri} health=\{archive_health(chassis.status)} rollup=\{archive_health(chassis.status, rollup=true)}",
    )
    for
      sensor in archive_children(
        archive,
        chassis.resource,
        "Sensors",
        "Sensor",
        async fn() { chassis.sensors(client) },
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
