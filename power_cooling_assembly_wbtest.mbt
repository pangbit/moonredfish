///|
async test "modern power and cooling components read only their own declared assembly" {
  let supply = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B"
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B"
  let fan = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B"
  let resources : Map[String, Json] = Map([])
  let cases = [
    (supply, "DEMO-PSU-FRU"),
    (battery, "DEMO-BATTERY-FRU"),
    (fan, "DEMO-FAN-FRU"),
  ]
  let expected_reads : Array[String] = []
  for (uri, part_number) in cases {
    let catalog = uri + "/Parts/catalog"
    resources[uri] = { "Assembly": { "@odata.id": Json::string(catalog) } }
    resources[catalog] = {
      "Assemblies": [
        {
          "MemberId": "0",
          "PartNumber": Json::string(part_number),
          "BinaryDataURI": Json::string(uri + "/Parts/image"),
        },
      ],
      "Assemblies@odata.count": 1,
    }
    expected_reads.push(uri)
    expected_reads.push(catalog)
  }
  let snapshot = Client::from_inventory(resources)
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let catalogs = [
    client.get(supply).power_supply().assembly(client),
    client.get(battery).battery().assembly(client),
    client.get(fan).fan().assembly(client),
  ]
  for i, observed in catalogs {
    let (owner, part_number) = cases[i]
    guard observed is Value(parts) && parts.members is Value([part]) else {
      fail("expected one embedded part for each owner")
    }
    assert_eq(parts.resource.uri, owner + "/Parts/catalog")
    assert_eq(parts.reported_count.value(), Some(1))
    assert_eq(part.part_number.value(), Some(part_number))
    assert_eq(part.binary_data_uri.value(), Some(owner + "/Parts/image"))
  }
  assert_eq(reads, expected_reads)
}

///|
async test "legacy embedded fans and supplies have no inferred assembly URI" {
  let rack = "/redfish/v1/Chassis/rack"
  let client = Client::from_inventory(Map([]))
  let legacy_thermal = parse_resource(rack + "/Thermal", {
    "Fans": [{ "MemberId": "B" }],
  }).thermal()
  let legacy_power = parse_resource(rack + "/Power", {
    "PowerSupplies": [{ "MemberId": "B" }],
  }).power()
  guard legacy_thermal.fans is Value([fan]) &&
    legacy_power.power_supplies is Value([supply]) else {
    fail("expected both legacy embedded components")
  }
  assert_true(fan.assembly(client) is Missing)
  assert_true(supply.assembly(client) is Missing)
  let fan_uri = rack + "/ThermalSubsystem/Fans/B"
  let fan = parse_resource(fan_uri, { "Assembly": null }).fan()
  assert_true(fan.assembly(client) is Null)
  let battery = parse_resource(rack + "/PowerSubsystem/Batteries/B", {}).battery()
  assert_true(battery.assembly(client) is Missing)
}
