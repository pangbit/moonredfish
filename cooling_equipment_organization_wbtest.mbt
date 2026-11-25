///|
async test "cooling unit and loop keep managing peers separate from physical placement" {
  let unit = "/redfish/v1/ThermalEquipment/CDUs/0"
  let loop_uri = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
  let site = "/redfish/v1/Facilities/catalog/B"
  let supervisor = "/redfish/v1/Managers/equipment"
  let missing = "/redfish/v1/Managers/unavailable"
  let shared = "/redfish/v1/Managers/shared"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        unit,
        {
          "Links": {
            "Facility": link(site),
            "Chassis": [link("/redfish/v1/Chassis/ignored")],
            "ManagedBy": [link(supervisor), link(missing), link(shared)],
          },
        },
      ),
      (
        loop_uri,
        { "Links": { "ManagedBy": [link(shared)], "Facility": link(site) } },
      ),
      (
        site,
        {
          "Id": "B",
          "FacilityType": "Building",
          "Links": { "ManagedBy": [link("/redfish/v1/Managers/facility")] },
        },
      ),
      (
        supervisor,
        {
          "Id": "equipment",
          "ManagerType": "ManagementController",
          "ManagerDiagnosticData": link(supervisor + "/Diagnostics"),
        },
      ),
      (shared, { "Id": "shared", "ManagerType": "EnclosureManager" }),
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
  let owner = client.get(unit).cooling_unit()
  let loop_info = client.get(loop_uri).cooling_loop()
  assert_eq(owner.containing_facility_uri().value(), Some(site))
  assert_eq(
    owner.managing_manager_uris().value(),
    Some([supervisor, missing, shared]),
  )
  assert_eq(loop_info.managing_manager_uris().value(), Some([shared]))
  assert_eq(seen, [unit, loop_uri])
  guard owner.containing_facility(client) is Value(place) else {
    fail("expected the cooling unit's directly named facility")
  }
  assert_eq(place.resource.uri, site)
  assert_eq(place.facility_type.value(), Some("Building"))
  assert_eq(seen, [unit, loop_uri, site])
  let managers = owner.managing_managers(client)
  guard managers.items is Value([a, b]) else {
    fail("expected ordered unit managers")
  }
  assert_eq([a.resource.uri, b.resource.uri], [supervisor, shared])
  assert_eq(managers.failures.length(), 1)
  assert_true(managers.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [unit, loop_uri, site, supervisor, missing, shared])
  guard loop_info.managing_managers(client).items is Value([c]) else {
    fail("expected the loop's only declared manager")
  }
  assert_eq(c.resource.uri, shared)
  assert_eq(c.manager_type.value(), Some("EnclosureManager"))
  assert_eq(seen, [unit, loop_uri, site, supervisor, missing, shared, shared])
}

///|
async test "cooling equipment never derives a manager or facility from adjacent links" {
  let unit = "/redfish/v1/ThermalEquipment/CDUs/0"
  let loop_uri = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
  let site = "/redfish/v1/Facilities/catalog/B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let owner = parse_resource(unit, {
    "Facility": link(site),
    "Links": {
      "Chassis": [link("/redfish/v1/Chassis/rack")],
      "ManagedBy": null,
    },
  }).cooling_unit()
  let loop_info = parse_resource(loop_uri, {
    "Links": { "Facility": link(site) },
    "CoolingManagerURI": "https://cooling-manager.example.invalid",
  }).cooling_loop()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.containing_facility_uri() is Missing)
  assert_true(owner.containing_facility(client) is Missing)
  assert_true(owner.managing_manager_uris() is Null)
  assert_true(loop_info.managing_manager_uris() is Missing)
  assert_true(owner.managing_managers(client).items is Null)
  assert_true(loop_info.managing_managers(client).items is Null)
  assert_eq(seen, [])
}
