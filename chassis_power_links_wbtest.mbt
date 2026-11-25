///|
async test "chassis distribution location and supplying outlets remain separate declarations" {
  let rack = "/redfish/v1/Chassis/rack"
  let distribution = "/redfish/v1/PowerEquipment/RackPDUs/0"
  let outlet = "/redfish/v1/PowerEquipment/FloorPDUs/0/Outlets/0"
  let missing = "/redfish/v1/PowerEquipment/FloorPDUs/0/Outlets/unavailable"
  let redundant = "/redfish/v1/PowerEquipment/FloorPDUs/1/Outlets/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        rack,
        {
          "Links": {
            "PowerDistribution": link(distribution),
            "PowerOutlets": [link(outlet), link(missing), link(redundant)],
            "PoweredBy": [link("/redfish/v1/Chassis/previous")],
            "ContainedBy": link("/redfish/v1/Chassis/parent"),
          },
        },
      ),
      (
        distribution,
        {
          "Id": "0",
          "EquipmentType": "RackPDU",
          "PowerCapacityVA": 6000,
          "Outlets": link(distribution + "/unexpected-outlet-list"),
        },
      ),
      (outlet, { "Id": "0", "VoltageType": "AC" }),
      (
        redundant,
        { "Id": "0", "VoltageType": null, "Status": { "Health": "Warning" } },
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
  let chassis = client.get(rack).chassis_info()
  assert_eq(chassis.power_distribution_uri().value(), Some(distribution))
  assert_eq(
    chassis.power_outlet_uris().value(),
    Some([outlet, missing, redundant]),
  )
  assert_eq(seen, [rack])
  guard chassis.power_distribution(client) is Value(unit) else {
    fail("expected the chassis-contained unit")
  }
  assert_eq(unit.resource.uri, distribution)
  assert_eq(unit.power_capacity_va.value(), Some(6000UL))
  assert_eq(seen, [rack, distribution])
  let items = chassis.power_outlets(client)
  guard items.items is Value([a, b]) else {
    fail("expected the two available supplying outlets")
  }
  assert_eq([a.resource.uri, b.resource.uri], [outlet, redundant])
  assert_eq(a.resource.id, b.resource.id)
  assert_eq(a.voltage_type.value(), Some("AC"))
  assert_true(b.voltage_type is Null)
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(items.failures.length(), 1)
  assert_true(items.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [rack, distribution, outlet, missing, redundant])
}

///|
async test "chassis power declarations do not infer from parent or deprecated links" {
  let rack = "/redfish/v1/Chassis/rack"
  let origin = parse_resource(rack, {
    "PoweredByParent": true,
    "PowerDistribution": {
      "@odata.id": "/redfish/v1/PowerEquipment/RackPDUs/0",
    },
    "Links": {
      "ContainedBy": { "@odata.id": "/redfish/v1/Chassis/parent" },
      "PoweredBy": [{ "@odata.id": "/redfish/v1/Chassis/old" }],
    },
  }).chassis_info()
  let explicit = parse_resource(rack, {
    "Links": { "PowerDistribution": null, "PowerOutlets": null },
  }).chassis_info()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(origin.power_distribution_uri() is Missing)
  assert_true(origin.power_outlet_uris() is Missing)
  assert_true(explicit.power_distribution_uri() is Null)
  assert_true(explicit.power_outlet_uris() is Null)
  assert_true(origin.power_distribution(client) is Missing)
  assert_true(explicit.power_distribution(client) is Null)
  assert_true(origin.power_outlets(client).items is Null)
  assert_true(explicit.power_outlets(client).items is Null)
  assert_eq(seen, [])
}
