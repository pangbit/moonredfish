///|
async test "drive physical enclosure and logical storage use independent declarations" {
  let drive_uri = "/redfish/v1/Chassis/origin/Drives/0"
  let enclosure = "/redfish/v1/Chassis/storage-shelf/0"
  let storage = "/redfish/v1/Systems/storage-host/Storage/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        drive_uri,
        {
          "Id": "0",
          "Links": {
            "Chassis": link(enclosure),
            "Storage": link(storage),
            "Volumes": [link(storage + "/Volumes/unrequested")],
          },
        },
      ),
      (
        enclosure,
        {
          "Id": "0",
          "ChassisType": "StorageEnclosure",
          "Drives": link(enclosure + "/Drives"),
        },
      ),
      (
        storage,
        {
          "Id": "0",
          "Status": { "Health": "Warning" },
          "Links": { "Enclosures": [link("/redfish/v1/Chassis/unrequested")] },
          "Volumes": link(storage + "/Volumes"),
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let disk = client.get(drive_uri).drive()
  assert_eq(disk.containing_chassis_uri().value(), Some(enclosure))
  assert_eq(disk.storage_subsystem_uri().value(), Some(storage))
  assert_eq(seen, [drive_uri])
  guard disk.containing_chassis(client) is Value(a) else {
    fail("expected explicitly declared physical enclosure")
  }
  assert_eq(a.resource.uri, enclosure)
  assert_eq(a.chassis_type.value(), Some("StorageEnclosure"))
  assert_eq(seen, [drive_uri, enclosure])
  guard disk.storage_subsystem(client) is Value(b) else {
    fail("expected separately declared storage subsystem")
  }
  assert_eq(b.resource.uri, storage)
  assert_eq(a.resource.id, b.resource.id)
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(seen, [drive_uri, enclosure, storage])
}

///|
async test "missing and null drive placement are not inferred and declared 404 is not hidden" {
  let uri = "/redfish/v1/Chassis/origin/Drives/0"
  let missing = "/redfish/v1/Systems/other/Storage/unavailable"
  let missing_links = parse_resource(uri, {
    "Chassis": { "@odata.id": "/redfish/v1/Chassis/origin" },
    "Links": {
      "Storage": null,
      "Volumes": [
        { "@odata.id": "/redfish/v1/Systems/other/Storage/0/Volumes/0" },
      ],
    },
  }).drive()
  let unavailable = parse_resource(uri, {
    "Links": { "Storage": { "@odata.id": Json::string(missing) } },
  }).drive()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(missing_links.containing_chassis_uri() is Missing)
  assert_true(missing_links.storage_subsystem_uri() is Null)
  assert_true(missing_links.containing_chassis(client) is Missing)
  assert_true(missing_links.storage_subsystem(client) is Null)
  assert_eq(seen, [])
  try unavailable.storage_subsystem(client) catch {
    HttpStatus(404) => ()
    _ => fail("expected the declared storage 404")
  } noraise {
    _ => fail("a declared but inaccessible storage target is not absence")
  }
  assert_eq(seen, [missing])
}
