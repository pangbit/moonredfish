///|
async test "chassis reads only its own explicitly contained systems" {
  let rack = "/redfish/v1/Chassis/rack"
  let tray = "/redfish/v1/Chassis/tray"
  let a = "/redfish/v1/Systems/node-a"
  let missing = "/redfish/v1/Systems/unavailable"
  let b = "/redfish/v1/Systems/node-b"
  let peer = "/redfish/v1/Systems/association-only"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        rack,
        {
          "Links": {
            "ComputerSystems": [link(a), link(missing), link(b)],
            "Contains": [link(tray)],
          },
        },
      ),
      (tray, { "Links": { "ComputerSystems": [link(peer)] } }),
      (a, { "Id": "node-a", "Status": { "Health": "OK" } }),
      (
        b,
        {
          "Id": "node-b",
          "Status": { "Health": "Warning" },
          "Links": { "Chassis": [link(rack), link(tray)] },
        },
      ),
      (peer, { "Links": { "Chassis": [link(rack)] } }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let chassis = client.get(rack).chassis_info()
  assert_eq(chassis.contained_system_uris().value(), Some([a, missing, b]))
  assert_eq(reads, [rack])
  let result = chassis.contained_systems(client)
  guard result.items is Value([first, second]) else {
    fail("expected the two readable systems from the chassis declaration")
  }
  assert_eq([first.resource.uri, second.resource.uri], [a, b])
  assert_eq(first.status.value().unwrap().health.value(), Some("OK"))
  assert_eq(second.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(first.chassis_links() is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, a, missing, b])
}

///|
async test "explicitly empty and absent chassis systems do not traverse elsewhere" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let system_link = { "@odata.id": "/redfish/v1/Systems/other" }
  let absent = parse_resource("/redfish/v1/Chassis/rack", {
    "ComputerSystems": [system_link],
    "Links": { "Contains": [{ "@odata.id": "/redfish/v1/Chassis/tray" }] },
  }).chassis_info()
  let empty = parse_resource("/redfish/v1/Chassis/tray", {
    "Links": { "ComputerSystems": [] },
  }).chassis_info()
  let unset = parse_resource("/redfish/v1/Chassis/sled", {
    "Links": { "ComputerSystems": null },
  }).chassis_info()
  assert_true(absent.contained_system_uris() is Missing)
  assert_true(empty.contained_system_uris() is Value([]))
  assert_true(unset.contained_system_uris() is Null)
  assert_true(absent.contained_systems(client).items is Null)
  assert_true(empty.contained_systems(client).items is Null)
  assert_true(unset.contained_systems(client).items is Null)
  assert_eq(reads, [])
}
