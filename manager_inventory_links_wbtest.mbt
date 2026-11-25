///|
async test "manager system and chassis inventories use independent declared link arrays" {
  let manager = "/redfish/v1/Managers/demo"
  let a = "/redfish/v1/Systems/0"
  let unavailable = "/redfish/v1/Systems/unavailable"
  let b = "/redfish/v1/Systems/1"
  let rack = "/redfish/v1/Chassis/0"
  let shared = "/redfish/v1/Chassis/2"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        manager,
        {
          "Links": {
            "ManagerForServers": [link(a), link(unavailable), link(b)],
            "ManagerForChassis": [link(rack), link(shared)],
            "ManagerInChassis": link("/redfish/v1/Chassis/location"),
          },
        },
      ),
      (
        a,
        {
          "Id": "0",
          "Status": { "Health": "OK" },
          "Links": { "Chassis": [link("/redfish/v1/Chassis/unrequested")] },
        },
      ),
      (b, { "Id": "1", "Status": { "Health": "Warning" } }),
      (rack, { "Id": "0", "Status": { "Health": "Critical" } }),
      (shared, { "Id": "2", "Status": { "Health": "OK" } }),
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
  let owner = client.get(manager).manager_info()
  assert_eq(owner.managed_system_uris().value(), Some([a, unavailable, b]))
  assert_eq(owner.managed_chassis_uris().value(), Some([rack, shared]))
  assert_eq(reads, [manager])
  let systems = owner.managed_systems(client)
  guard systems.items is Value([s0, s1]) else {
    fail("expected two readable managed systems")
  }
  assert_eq([s0.resource.uri, s1.resource.uri], [a, b])
  assert_eq(s0.status.value().unwrap().health.value(), Some("OK"))
  assert_eq(s1.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(systems.failures.length(), 1)
  assert_true(systems.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [manager, a, unavailable, b])
  let chassis = owner.managed_chassis(client)
  guard chassis.items is Value([c0, c1]) else {
    fail("expected separately declared chassis in source order")
  }
  assert_eq(c0.resource.id, s0.resource.id)
  assert_eq([c0.resource.uri, c1.resource.uri], [rack, shared])
  assert_eq(c0.status.value().unwrap().health.value(), Some("Critical"))
  assert_true(chassis.failures.is_empty())
  assert_eq(reads, [manager, a, unavailable, b, rack, shared])
}

///|
async test "physical manager location never fills missing or null managed declarations" {
  let manager = "/redfish/v1/Managers/demo"
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = parse_resource(manager, {
    "ManagerForServers": [{ "@odata.id": "/redfish/v1/Systems/0" }],
    "Links": {
      "ManagerForChassis": null,
      "ManagerInChassis": { "@odata.id": "/redfish/v1/Chassis/location" },
    },
  }).manager_info()
  assert_true(owner.managed_system_uris() is Missing)
  assert_true(owner.managed_chassis_uris() is Null)
  let systems = owner.managed_systems(client)
  let chassis = owner.managed_chassis(client)
  assert_true(systems.items is Null && systems.failures.is_empty())
  assert_true(chassis.items is Null && chassis.failures.is_empty())
  assert_eq(reads, [])
}
