///|
async test "loop connectivity is separate from the physical chassis and facility" {
  let connected = "/redfish/v1/Chassis/rack"
  let enclosing = "/redfish/v1/Chassis/coolant-bay"
  let site = "/redfish/v1/Facilities/catalog/B"
  let first = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
  let missing = "/redfish/v1/ThermalEquipment/CoolingLoops/unavailable"
  let second = "/redfish/v1/ThermalEquipment/CoolingLoops/1"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        connected,
        {
          "Links": {
            "ConnectedCoolingLoops": [link(first), link(missing), link(second)],
            "CoolingUnits": [link("/redfish/v1/ThermalEquipment/CDUs/ignored")],
          },
        },
      ),
      (
        first,
        {
          "Id": "0",
          "CoolantLevelPercent": { "Reading": 0 },
          "PrimaryCoolantConnectors": link(first + "/Supply"),
          "Links": { "Chassis": link(enclosing), "Facility": link(site) },
        },
      ),
      (second, { "Id": "1", "Links": { "Chassis": null } }),
      (enclosing, { "Id": "coolant-bay", "ChassisType": "Enclosure" }),
      (
        site,
        {
          "Id": "B",
          "FacilityType": "Building",
          "Links": { "CoolingLoops": [link(first)] },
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
  let chassis = client.get(connected).chassis_info()
  assert_eq(
    chassis.connected_cooling_loop_uris().value(),
    Some([first, missing, second]),
  )
  assert_eq(seen, [connected])
  let loops = chassis.connected_cooling_loops(client)
  guard loops.items is Value([a, b]) else {
    fail("expected ordered connected loops")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.coolant_level_percent.value().unwrap().reading.value(), Some(0.0))
  assert_eq(loops.failures.length(), 1)
  assert_true(loops.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(a.containing_chassis_uri().value(), Some(enclosing))
  assert_eq(a.containing_facility_uri().value(), Some(site))
  assert_true(b.containing_chassis(client) is Null)
  assert_true(b.containing_facility(client) is Missing)
  assert_eq(seen, [connected, first, missing, second])
  guard a.containing_chassis(client) is Value(physical) else {
    fail("expected named enclosing chassis")
  }
  assert_eq(physical.resource.uri, enclosing)
  assert_eq(physical.chassis_type.value(), Some("Enclosure"))
  guard a.containing_facility(client) is Value(place) else {
    fail("expected separately named enclosing facility")
  }
  assert_eq(place.resource.uri, site)
  assert_eq(place.facility_type.value(), Some("Building"))
  assert_eq(seen, [connected, first, missing, second, enclosing, site])
}

///|
async test "missing or null loop topology does not borrow nearby references" {
  let chassis = "/redfish/v1/Chassis/rack"
  let loop_ = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let owner = parse_resource(chassis, {
    "ConnectedCoolingLoops": [link(loop_)],
    "Links": { "ConnectedCoolingLoops": null },
  }).chassis_info()
  let loop_info = parse_resource(loop_, {
    "Chassis": link(chassis),
    "Links": { "Facility": null },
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
  assert_true(owner.connected_cooling_loop_uris() is Null)
  assert_true(owner.connected_cooling_loops(client).items is Null)
  assert_true(loop_info.containing_chassis_uri() is Missing)
  assert_true(loop_info.containing_facility_uri() is Null)
  assert_true(loop_info.containing_chassis(client) is Missing)
  assert_true(loop_info.containing_facility(client) is Null)
  assert_eq(seen, [])
}
