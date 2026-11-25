///|
async test "cooling topology preserves independent containment in both directions" {
  let rack = "/redfish/v1/Chassis/rack"
  let bay = "/redfish/v1/Chassis/bay"
  let shared = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
  let missing = "/redfish/v1/ThermalEquipment/plant/LiquidModules/unavailable"
  let unseen = "/redfish/v1/Chassis/outside"
  let misleading = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        rack,
        {
          "Links": {
            "CoolingUnits": [link(shared), link(missing)],
            "CooledBy": [link(misleading)],
          },
        },
      ),
      (bay, { "Links": { "CoolingUnits": [link(shared)] } }),
      (
        shared,
        {
          "EquipmentType": "CDU",
          "Links": {
            "Chassis": [link(bay), link(unseen)],
            "ManagedBy": [link("/redfish/v1/Managers/ignored")],
          },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let rack_info = client.get(rack).chassis_info()
  let bay_info = client.get(bay).chassis_info()
  let unit = client.get_cooling_unit(shared)
  assert_eq(rack_info.cooling_unit_links().value(), Some([shared, missing]))
  assert_eq(bay_info.cooling_unit_links().value(), Some([shared]))
  assert_eq(unit.chassis_links().value(), Some([bay, unseen]))
  assert_eq(reads, [rack, bay, shared])
  let units = rack_info.cooling_units(client)
  guard units.items is Value([unit]) else {
    fail("expected one declared readable unit")
  }
  assert_eq(unit.resource.uri, shared)
  assert_eq(unit.equipment_type.value(), Some("CDU"))
  assert_eq(units.failures.length(), 1)
  assert_true(units.failures.get(missing) is Some(HttpStatus(404)))
  let chassis = unit.chassis(client)
  guard chassis.items is Value([listed]) else {
    fail("expected one declared readable chassis")
  }
  assert_eq(listed.resource.uri, bay)
  assert_eq(chassis.failures.length(), 1)
  assert_true(chassis.failures.get(unseen) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, bay, shared, shared, missing, bay, unseen])
}

///|
test "cooling containment distinguishes absent null empty and unrelated cooling declarations" {
  let path = "/redfish/v1/Chassis/rack"
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  assert_true(
    parse_resource(path, {}).chassis_info().cooling_unit_links() is Missing,
  )
  assert_true(
    parse_resource(path, { "Links": null }).chassis_info().cooling_unit_links()
    is Null,
  )
  let unrelated = parse_resource(path, {
    "Links": {
      "CooledBy": [{ "@odata.id": "/redfish/v1/Chassis/rack/Fans/0" }],
    },
  }).chassis_info()
  assert_true(unrelated.cooling_unit_links() is Missing)
  let empty = parse_resource(path, { "Links": { "CoolingUnits": [] } })
  assert_true(empty.chassis_info().cooling_unit_links() is Value([]))
  assert_true(
    parse_resource(owner, {}).cooling_unit().chassis_links() is Missing,
  )
  assert_true(
    parse_resource(owner, { "Links": { "Chassis": null } })
    .cooling_unit()
    .chassis_links()
    is Null,
  )
  assert_true(
    parse_resource(owner, { "Links": { "Chassis": [] } })
    .cooling_unit()
    .chassis_links()
    is Value([]),
  )
}
