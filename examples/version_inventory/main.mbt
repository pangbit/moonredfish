///|
fn link(uri : String) -> Json {
  { "@odata.id": @json.to_json(uri) }
}

///|
fn snapshot() -> Map[String, Json] {
  let update = "/redfish/v1/UpdateService"
  let firmware = update + "/FirmwareInventory"
  let software = update + "/SoftwareInventory"
  let next = firmware + "?$skip=2"
  Map([
    ("/redfish/v1/", { "UpdateService": link(update) }),
    (
      update,
      {
        "FirmwareInventory": link(firmware),
        "SoftwareInventory": link(software),
      },
    ),
    (
      firmware,
      {
        "Members": [
          link(firmware + "/controller"),
          link(firmware + "/unavailable"),
        ],
        "Members@odata.nextLink": @json.to_json(next),
      },
    ),
    (next, { "Members": [link(firmware + "/bios")] }),
    (
      firmware + "/controller",
      {
        "Version": "2.8",
        "Status": { "State": "Enabled", "Health": "OK" },
        "RelatedItem": [
          link("/redfish/v1/Systems/node/Storage/array/Controllers/primary"),
        ],
      },
    ),
    (
      firmware + "/bios",
      {
        "Version": "1.4",
        "Status": { "State": "StandbyOffline" },
        "RelatedItem": [],
      },
    ),
    (software, { "Members": [link(software + "/driver")] }),
    (
      software + "/driver",
      {
        "Version": "3.1",
        "Status": { "State": "Enabled", "Health": "OK" },
        "RelatedItem": [link("/redfish/v1/Systems/node")],
      },
    ),
  ])
}

///|
fn text(field : @moonredfish.Field[String]) -> String {
  match field {
    Value(value) => value
    Null => "null"
    Missing => "not reported"
  }
}

///|
fn print_inventory(
  kind : String,
  result : @moonredfish.TypedCollection[@moonredfish.SoftwareInventory],
) -> Unit {
  println(kind)
  if result.collection_error() is Some(error) {
    println(error.to_string())
  }
  for item in result.items.value().unwrap_or([]) {
    let status = match item.status {
      Value(s) => "state=\{text(s.state)} health=\{text(s.health)}"
      Missing => "status=not reported"
      Null => "status=null"
    }
    println("  \{item.resource.uri} version=\{text(item.version)} \{status}")
    let links = item.related_item_links() catch {
      _ => {
        println("    related links unreadable")
        continue
      }
    }
    match links {
      Missing => println("    related not reported")
      Null => println("    related null")
      Value([]) => println("    related []")
      Value(paths) =>
        for path in paths {
          println("    related " + path)
        }
    }
  }
}

///|
async fn main {
  match @env.args() {
    [_] => ()
    [_, "--archive", path] => {
      print_firmware_archive(path)
      return
    }
    [_, "--target-stages-json", path, key] => {
      let archive = @snapshot_archive.load(path, "firmware target stages")
      println(target_stages_json(archive.resources, key).stringify())
      return
    }
    [_, "--images-for-target-json", path, target] => {
      let archive = @snapshot_archive.load(path, "firmware images for target")
      println(images_for_target_json(archive.resources, target).stringify())
      return
    }
    _ => fail("usage: version_inventory [--archive ARCHIVE | --target-stages-json ARCHIVE IMAGE_KEY | --images-for-target-json ARCHIVE TARGET_KEY]")
  }
  let client = @moonredfish.Client::from_inventory(snapshot())
  if client.update_service(client.service_root()) is Value(update) {
    print_inventory("Firmware", client.list_firmware_inventory(update))
    print_inventory("Software", client.list_software_inventory(update))
  }
}
