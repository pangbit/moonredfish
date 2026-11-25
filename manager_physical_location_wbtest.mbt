///|
async test "manager and chassis physical links do not follow management associations" {
  let manager = "/redfish/v1/Managers/demo"
  let second = "/redfish/v1/Managers/second"
  let unavailable = "/redfish/v1/Managers/unavailable"
  let location = "/redfish/v1/Chassis/location"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        manager,
        {
          "Id": "demo",
          "ManagerType": "BMC",
          "Links": {
            "ManagerInChassis": link(location),
            "ManagerForChassis": [link("/redfish/v1/Chassis/managed")],
          },
        },
      ),
      (second, { "Id": "second", "ManagerType": "EnclosureManager" }),
      (
        location,
        {
          "Id": "location",
          "ChassisType": "Enclosure",
          "Links": {
            "ManagersInChassis": [
              link(second),
              link(unavailable),
              link(manager),
            ],
            "ManagedBy": [link("/redfish/v1/Managers/remote")],
          },
        },
      ),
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
  assert_eq(owner.containing_chassis_uri().value(), Some(location))
  assert_eq(reads, [manager])
  guard owner.containing_chassis(client) is Value(chassis) else {
    fail("expected explicitly linked physical chassis")
  }
  assert_eq(chassis.resource.uri, location)
  assert_eq(chassis.chassis_type.value(), Some("Enclosure"))
  assert_eq(
    chassis.contained_manager_uris().value(),
    Some([second, unavailable, manager]),
  )
  assert_eq(reads, [manager, location])
  let contained = chassis.contained_managers(client)
  guard contained.items is Value([a, b]) else {
    fail("expected only readable contained managers")
  }
  assert_eq([a.resource.uri, b.resource.uri], [second, manager])
  assert_eq(a.manager_type.value(), Some("EnclosureManager"))
  assert_true(a.containing_chassis_uri() is Missing)
  assert_eq(contained.failures.length(), 1)
  assert_true(contained.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [manager, location, second, unavailable, manager])
}

///|
async test "physical location declarations preserve absence and do not infer either direction" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let manager = "/redfish/v1/Managers/demo"
  let chassis = "/redfish/v1/Chassis/rack"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let no_location = parse_resource(manager, {
    "Links": { "ManagerForChassis": [link(chassis)] },
  }).manager_info()
  let null_location = parse_resource(manager, {
    "Links": { "ManagerInChassis": null, "ManagerForChassis": [link(chassis)] },
  }).manager_info()
  let no_managers = parse_resource(chassis, {
    "Links": { "ManagedBy": [link(manager)] },
  }).chassis_info()
  let null_managers = parse_resource(chassis, {
    "Links": { "ManagersInChassis": null, "ManagedBy": [link(manager)] },
  }).chassis_info()
  assert_true(no_location.containing_chassis_uri() is Missing)
  assert_true(no_location.containing_chassis(client) is Missing)
  assert_true(null_location.containing_chassis_uri() is Null)
  assert_true(null_location.containing_chassis(client) is Null)
  assert_true(no_managers.contained_manager_uris() is Missing)
  assert_true(null_managers.contained_manager_uris() is Null)
  assert_true(no_managers.contained_managers(client).items is Null)
  assert_true(null_managers.contained_managers(client).items is Null)
  assert_eq(reads, [])
}
