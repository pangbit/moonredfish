///|
async test "system and chassis retain their separately declared managing peers" {
  let node = "/redfish/v1/Systems/node"
  let rack = "/redfish/v1/Chassis/rack"
  let primary = "/redfish/v1/Managers/system"
  let shared = "/redfish/v1/Managers/shared"
  let unavailable = "/redfish/v1/Managers/unavailable"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        node,
        {
          "Links": {
            "ManagedBy": [link(primary), link(unavailable), link(shared)],
          },
        },
      ),
      (
        rack,
        {
          "Links": {
            "ManagedBy": [link(shared)],
            "ManagersInChassis": [link("/redfish/v1/Managers/local")],
          },
        },
      ),
      (
        primary,
        {
          "Id": "system",
          "ManagerType": "BMC",
          "ManagerDiagnosticData": link(primary + "/DiagnosticData"),
          "Links": { "ManagerForServers": [link(node)] },
        },
      ),
      (shared, { "Id": "shared", "ManagerType": "EnclosureManager" }),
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
  let system = client.get(node).system_info()
  let chassis = client.get(rack).chassis_info()
  assert_eq(
    system.managing_manager_uris().value(),
    Some([primary, unavailable, shared]),
  )
  assert_eq(chassis.managing_manager_uris().value(), Some([shared]))
  assert_eq(reads, [node, rack])
  let for_system = system.managing_managers(client)
  guard for_system.items is Value([a, b]) else {
    fail("expected the ordered readable system managers")
  }
  assert_eq([a.resource.uri, b.resource.uri], [primary, shared])
  assert_eq(a.manager_type.value(), Some("BMC"))
  assert_eq(for_system.failures.length(), 1)
  assert_true(for_system.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [node, rack, primary, unavailable, shared])
  let for_chassis = chassis.managing_managers(client)
  guard for_chassis.items is Value([c]) else {
    fail("expected only the separately declared chassis manager")
  }
  assert_eq(c.resource.uri, shared)
  assert_eq(c.manager_type.value(), Some("EnclosureManager"))
  assert_true(for_chassis.failures.is_empty())
  assert_eq(reads, [node, rack, primary, unavailable, shared, shared])
}

///|
async test "missing null or empty managing arrays do not use typed peer or top level fallbacks" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let manager = { "@odata.id": "/redfish/v1/Managers/demo" }
  let system = parse_resource("/redfish/v1/Systems/node", {
    "ManagedBy": [manager],
  }).system_info()
  let chassis = parse_resource("/redfish/v1/Chassis/rack", {
    "Links": { "ManagedBy": null, "ManagersInChassis": [manager] },
  }).chassis_info()
  let empty = parse_resource("/redfish/v1/Chassis/blank", {
    "Links": { "ManagedBy": [], "ManagersInChassis": [manager] },
  }).chassis_info()
  assert_true(system.managing_manager_uris() is Missing)
  assert_true(chassis.managing_manager_uris() is Null)
  assert_true(empty.managing_manager_uris() is Value([]))
  assert_true(system.managing_managers(client).items is Null)
  assert_true(chassis.managing_managers(client).items is Null)
  assert_true(empty.managing_managers(client).items is Null)
  assert_eq(reads, [])
}
