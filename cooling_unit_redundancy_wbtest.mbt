///|
async test "cooling unit keeps group families and full member URIs independent" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
  let standby = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let supply = owner + "/Supply/0"
  let outlet = owner + "/Return/0"
  let pump_path = owner + "/PumpRack/B"
  let strainer = owner + "/Strainers/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Id": "B",
          "Status": { "Health": "OK" },
          "CoolingUnitRedundancy": [
            {
              "GroupName": "Shared load",
              "RedundancyGroup": [link(owner), link(standby)],
              "Status": { "Health": "Warning" },
            },
          ],
          "CoolantConnectorRedundancy": [
            {
              "GroupName": "Liquid ports",
              "RedundancyGroup": [link(outlet), link(supply)],
              "Status": { "Health": "OK" },
            },
          ],
          "FilterRedundancy": [
            { "GroupName": "Strainers", "RedundancyGroup": [link(strainer)] },
          ],
          "PumpRedundancy": [
            { "GroupName": "Pump bay", "RedundancyGroup": [link(pump_path)] },
          ],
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
  let unit = client.get_cooling_unit(owner)
  guard unit.cooling_unit_redundancy() is Value([cu]) &&
    unit.coolant_connector_redundancy() is Value([ports]) &&
    unit.filter_redundancy() is Value([filters]) &&
    unit.pump_redundancy() is Value([pumps]) &&
    unit.status is Value(unit_health) &&
    cu.status is Value(group_health) else {
    fail("expected all four declared families and unit and group health")
  }
  assert_eq(cu.group_name.value(), Some("Shared load"))
  assert_eq(cu.member_links.value(), Some([owner, standby]))
  assert_eq(unit_health.health.value(), Some("OK"))
  assert_eq(group_health.health.value(), Some("Warning"))
  assert_eq(ports.member_links.value(), Some([outlet, supply]))
  assert_eq(filters.member_links.value(), Some([strainer]))
  assert_eq(pumps.member_links.value(), Some([pump_path]))
  assert_true(filters.status is Missing && pumps.status is Missing)
  assert_eq(reads, [owner])
}

///|
test "cooling unit redundancy preserves absence null empty and declaration errors" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let unit = parse_resource(owner, {
    "CoolantConnectorRedundancy": null,
    "FilterRedundancy": [],
    "PumpRedundancy": [{ "RedundancyGroup": null }],
  }).cooling_unit()
  assert_true(unit.cooling_unit_redundancy() is Missing)
  assert_true(unit.coolant_connector_redundancy() is Null)
  assert_true(unit.filter_redundancy() is Value([]))
  guard unit.pump_redundancy() is Value([group]) else {
    fail("expected reported group without a numeric or object fallback")
  }
  assert_true(group.member_links is Null)
  let malformed = parse_resource(owner, {
    "PumpRedundancy": [{ "RedundancyGroup": ["pump"] }],
  }).cooling_unit()
  try malformed.pump_redundancy() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a malformed member to fail")
  }
}
