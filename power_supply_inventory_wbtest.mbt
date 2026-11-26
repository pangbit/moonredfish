///|
async test "modern power inventory retains rated watts and health around a paginated member 404" {
  let chassis = "/redfish/v1/Chassis/rack"
  let subsystem = chassis + "/PowerSubsystem"
  let supplies = subsystem + "/PowerSupplies"
  let next = supplies + "?$skip=2"
  let first = supplies + "/B"
  let missing = supplies + "/unavailable"
  let last = supplies + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (chassis, { "Id": "rack", "PowerSubsystem": link(subsystem) }),
      (
        subsystem,
        {
          "Id": "PowerSubsystem",
          "PowerSupplies": link(supplies),
          "PowerSupplyRedundancy": [
            {
              "GroupName": "Main",
              "RedundancyType": "NPlusM",
              "MinNeededInGroup": 2,
              "Status": { "Health": "OK" },
              "RedundancyGroup": [
                link(last),
                link(missing),
                link(first),
                link(supplies + "/C"),
              ],
            },
          ],
        },
      ),
      (
        supplies,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "PowerCapacityWatts": 1600,
          "Status": { "State": "Enabled", "Health": "OK" },
          "Metrics": link(first + "/Metrics"),
        },
      ),
      (
        last,
        {
          "Id": "A",
          "PowerCapacityWatts": 750.5,
          "Status": { "State": "Enabled", "Health": "Warning" },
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
  guard client.power_subsystem(client.get(chassis)) is Value(power) else {
    fail("expected the advertised subsystem")
  }
  let found = client.list_power_supplies(power)
  guard power.power_supply_redundancy() is Value([group]) else {
    fail("expected the declared power supply group")
  }
  assert_true(group.group_name is Value("Main"))
  guard group.status is Value(group_status) else {
    fail("expected reported group status")
  }
  assert_true(group_status.health is Value("OK"))
  assert_eq(
    group.member_links.value(),
    Some([last, missing, first, supplies + "/C"]),
  )
  guard found.items is Value([b, a]) else { fail("expected two supplies") }
  assert_eq(found.failures.length(), 1)
  assert_true(found.failures.get(missing) is Some(HttpStatus(404)))
  guard b.resource is Some(source_b) && a.resource is Some(source_a) else {
    fail("expected both source resources")
  }
  assert_eq([source_b.uri, source_a.uri], [first, last])
  assert_eq(b.power_capacity_watts.value(), Some(1600.0))
  assert_eq(a.power_capacity_watts.value(), Some(750.5))
  guard b.status is Value(status_b) && a.status is Value(status_a) else {
    fail("expected reported status")
  }
  assert_eq([status_b.state.value(), status_a.state.value()], [
    Some("Enabled"),
    Some("Enabled"),
  ])
  assert_eq([status_b.health.value(), status_a.health.value()], [
    Some("OK"),
    Some("Warning"),
  ])
  assert_eq(reads, [chassis, subsystem, supplies, next, first, missing, last])
  try client.power_supplies(power) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ =>
      fail("strict power supply inventory must raise the missing member error")
  }
}

///|
test "power supply input descriptions preserve their resource form and reported voltage" {
  let power = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "PowerSupplies": [
      { "PowerSupplyType": "FutureSupply", "LineInputVoltage": 0 },
      { "PowerSupplyType": null, "LineInputVoltageType": "FutureLine" },
      { "LineInputVoltageType": null, "LineInputVoltage": 231.5 },
    ],
  }).power()
  guard power.power_supplies is Value([first, second, third]) else {
    fail("expected three embedded supplies")
  }
  assert_true(first.power_supply_type is Value("FutureSupply"))
  assert_true(first.line_input_voltage_type is Missing && first.line_input_voltage is Value(0.0))
  assert_true(second.power_supply_type is Null && second.line_input_voltage_type is Value("FutureLine"))
  assert_true(second.line_input_voltage is Missing && second.input_nominal_voltage_type is Missing)
  assert_true(third.power_supply_type is Missing && third.line_input_voltage_type is Null)
  assert_true(third.line_input_voltage is Value(231.5))

  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
  let supply = parse_resource(uri, {
    "PowerSupplyType": "DC", "InputNominalVoltageType": "FutureNominal",
  }).power_supply()
  assert_true(supply.power_supply_type is Value("DC"))
  assert_true(supply.input_nominal_voltage_type is Value("FutureNominal"))
  assert_true(supply.line_input_voltage_type is Missing && supply.line_input_voltage is Missing)
  let absent = parse_resource(uri, { "InputNominalVoltageType": null }).power_supply()
  assert_true(absent.input_nominal_voltage_type is Null && absent.power_supply_type is Missing)
}

///|
test "embedded and standalone supplies retain reported firmware text and hot-plug capability" {
  let power_uri = "/redfish/v1/Chassis/rack/Power"
  let supply_uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
  let records : Array[Json] = [
    { "FirmwareVersion": " 001.07-B ", "HotPluggable": false },
    { "FirmwareVersion": "", "HotPluggable": true },
    { "FirmwareVersion": null },
    { "HotPluggable": null },
  ]
  for i, body in records {
    let power = parse_resource(power_uri, { "PowerSupplies": Json::array([body]) }).power()
    guard power.power_supplies is Value([embedded]) else { fail("expected one supply") }
    let standalone = parse_resource(supply_uri, body).power_supply()
    for supply in [embedded, standalone] {
      match i {
        0 => {
          assert_true(supply.firmware_version is Value(" 001.07-B "))
          assert_true(supply.hot_pluggable is Value(false))
        }
        1 => {
          assert_true(supply.firmware_version is Value(""))
          assert_true(supply.hot_pluggable is Value(true))
        }
        2 => assert_true(supply.firmware_version is Null && supply.hot_pluggable is Missing)
        _ => assert_true(supply.firmware_version is Missing && supply.hot_pluggable is Null)
      }
    }
  }
  let hardware_only = parse_resource(supply_uri, { "Version": "HW-03" }).power_supply()
  assert_true(hardware_only.firmware_version is Missing)
}

///|
test "supply hardware revision and spare part number keep independent field states" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
  let body : Json = {
    "Version": " 0003-B ", "FirmwareVersion": "FW-07",
    "PartNumber": "00042-A", "SparePartNumber": " 00918-B ",
  }
  let standalone = parse_resource(uri, body).power_supply()
  let embedded = parse_powersupply(body, None)
  assert_true(standalone.hardware_version() is Value(" 0003-B "))
  assert_true(embedded.hardware_version() is Missing)
  for supply in [standalone, embedded] {
    assert_true(supply.firmware_version is Value("FW-07"))
    assert_true(supply.part_number is Value("00042-A"))
    assert_true(supply.spare_part_number is Value(" 00918-B "))
  }
  let current_only : Json = { "FirmwareVersion": "FW-07", "PartNumber": "00042-A" }
  let unreported = parse_resource(uri, current_only).power_supply()
  assert_true(unreported.hardware_version() is Missing && unreported.spare_part_number is Missing)
  assert_true(parse_powersupply(current_only, None).spare_part_number is Missing)
  let no_values : Json = { "Version": null, "SparePartNumber": null }
  let unavailable = parse_resource(uri, no_values).power_supply()
  assert_true(unavailable.hardware_version() is Null && unavailable.spare_part_number is Null)
  assert_true(parse_powersupply(no_values, None).spare_part_number is Null)
  let empty = parse_resource(uri, { "Version": "", "SparePartNumber": "" }).power_supply()
  assert_true(empty.hardware_version() is Value("") && empty.spare_part_number is Value(""))
}

///|
test "legacy supply power and efficiency preserve independent reported values" {
  let power = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "PowerSupplies": [
      { "PowerInputWatts": 500.5, "PowerOutputWatts": 400.25, "EfficiencyPercent": 92.5,
        "LastPowerOutputWatts": 375.75, "PowerCapacityWatts": 1400 },
      { "PowerInputWatts": 0, "PowerOutputWatts": null, "LastPowerOutputWatts": 16 },
      { "PowerInputWatts": null, "PowerOutputWatts": 0, "EfficiencyPercent": 0 },
      { "EfficiencyPercent": null, "LastPowerOutputWatts": 30, "PowerCapacityWatts": 900 },
    ],
  }).power()
  guard power.power_supplies is Value([a, b, c, d]) else {
    fail("expected the four embedded supply reports")
  }
  assert_true(a.power_input_watts() is Value(500.5))
  assert_true(a.power_output_watts() is Value(400.25))
  assert_true(a.efficiency_percent() is Value(92.5))
  assert_true(a.last_power_output_watts is Value(375.75) && a.power_capacity_watts is Value(1400.0))
  assert_true(b.power_input_watts() is Value(0.0) && b.power_output_watts() is Null)
  assert_true(b.efficiency_percent() is Missing && b.last_power_output_watts is Value(16.0))
  assert_true(c.power_input_watts() is Null && c.power_output_watts() is Value(0.0))
  assert_true(c.efficiency_percent() is Value(0.0))
  assert_true(d.power_input_watts() is Missing && d.power_output_watts() is Missing)
  assert_true(d.efficiency_percent() is Null)
}

///|
test "standalone supply never supplies a legacy measurement" {
  let modern = parse_resource("/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2", {
    "PowerInputWatts": 10, "PowerOutputWatts": 9, "EfficiencyPercent": 90,
    "PowerCapacityWatts": 1200, "Metrics": { "@odata.id": "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2/Metrics" },
  }).power_supply()
  assert_true(modern.power_input_watts() is Missing && modern.power_output_watts() is Missing)
  assert_true(modern.efficiency_percent() is Missing && modern.power_capacity_watts is Value(1200.0))
}

///|
test "standalone supply efficiency ratings preserve declared pairs and availability" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
  let supply = parse_resource(uri, {
    "EfficiencyRatings": [
      { "LoadPercent": 75.5, "EfficiencyPercent": 93.25 },
      null,
      { "LoadPercent": 25, "EfficiencyPercent": 88.75 },
      { "LoadPercent": 0, "EfficiencyPercent": null },
      { "LoadPercent": null },
      { "EfficiencyPercent": 0 },
    ],
  }).power_supply()
  guard supply.efficiency_ratings() is Value([Value(a), Null, Value(b), Value(c), Value(d), Value(e)]) else {
    fail("expected six rating positions in declaration order")
  }
  assert_true(a.load_percent is Value(75.5) && a.efficiency_percent is Value(93.25))
  assert_true(b.load_percent is Value(25.0) && b.efficiency_percent is Value(88.75))
  assert_true(c.load_percent is Value(0.0) && c.efficiency_percent is Null)
  assert_true(d.load_percent is Null && d.efficiency_percent is Missing)
  assert_true(e.load_percent is Missing && e.efficiency_percent is Value(0.0))
  assert_true(supply.efficiency_percent() is Missing)

  let missing = parse_resource(uri, { "EfficiencyPercent": 92.5 }).power_supply()
  assert_true(missing.efficiency_ratings() is Missing)
  assert_true(parse_resource(uri, { "EfficiencyRatings": null }).power_supply().efficiency_ratings() is Null)
  assert_true(parse_resource(uri, { "EfficiencyRatings": [] }).power_supply().efficiency_ratings() is Value([]))
  let legacy = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "PowerSupplies": [{ "EfficiencyPercent": 92.5, "EfficiencyRatings": [] }],
  }).power()
  guard legacy.power_supplies is Value([embedded]) else {
    fail("expected one embedded supply")
  }
  assert_true(embedded.efficiency_percent() is Value(92.5))
  assert_true(embedded.efficiency_ratings() is Missing)
}

///|
test "standalone supply describes its input condition and single output independently" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/rectifier"
  let saved = parse_resource(uri, {
    "LineInputStatus": "Normal",
    "InputNominalVoltageType": "AC200To240V",
    "OutputNominalVoltageType": "DC48V",
  }).power_supply()
  assert_true(saved.line_input_status() is Value("Normal"))
  assert_true(saved.input_nominal_voltage_type is Value("AC200To240V"))
  assert_true(saved.output_nominal_voltage_type() is Value("DC48V"))
  assert_true(saved.output_rails() is Missing)

  let future = parse_resource(uri, {
    "LineInputStatus": "FutureCondition", "OutputNominalVoltageType": "FutureOutput",
  }).power_supply()
  assert_true(future.line_input_status() is Value("FutureCondition"))
  assert_true(future.output_nominal_voltage_type() is Value("FutureOutput"))
  let rails = parse_resource(uri, {
    "LineInputStatus": null, "InputNominalVoltageType": "AC200To240V",
    "OutputRails": [{ "NominalVoltage": 48 }],
  }).power_supply()
  assert_true(rails.line_input_status() is Null && rails.output_nominal_voltage_type() is Missing)
  let sparse = parse_resource(uri, { "OutputNominalVoltageType": null }).power_supply()
  assert_true(sparse.line_input_status() is Missing && sparse.output_nominal_voltage_type() is Null)
  let legacy = parse_powersupply(saved.json, None)
  assert_true(legacy.line_input_status() is Missing && legacy.output_nominal_voltage_type() is Missing)
}

///|
test "embedded and standalone input ranges keep their wire shape and declaration order" {
  let power = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "PowerSupplies": [{
      "LineInputVoltage": 0,
      "InputRanges": [
        { "InputType": "AC", "MinimumVoltage": 200.5, "MaximumVoltage": 240,
          "MinimumFrequencyHz": 47.5, "MaximumFrequencyHz": 63, "OutputWattage": 950.5 },
        null,
        { "InputType": "FutureInput", "MinimumVoltage": null, "MinimumFrequencyHz": 0,
          "CapacityWatts": 1000 },
      ],
    }],
  }).power()
  guard power.power_supplies is Value([supply]) else { fail("missing legacy supply") }
  guard supply.legacy_input_ranges() is Value([Value(a), Null, Value(b)]) else {
    fail("expected ordered legacy ranges")
  }
  assert_true(a.input_type is Value("AC") && a.minimum_voltage is Value(200.5))
  assert_true(a.maximum_voltage is Value(240.0) && a.minimum_frequency_hz is Value(47.5))
  assert_true(a.maximum_frequency_hz is Value(63.0) && a.output_wattage is Value(950.5))
  assert_true(b.input_type is Value("FutureInput") && b.minimum_voltage is Null)
  assert_true(b.minimum_frequency_hz is Value(0.0) && b.maximum_voltage is Missing)
  assert_true(b.maximum_frequency_hz is Missing && b.output_wattage is Missing)
  assert_true(supply.modern_input_ranges() is Missing)

  let modern = parse_resource("/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2", {
    "InputNominalVoltageType": "AC200To240V",
    "InputRanges": [
      { "NominalVoltageType": "FutureNominal", "CapacityWatts": 725.5 },
      { "InputType": "DC", "OutputWattage": 900 },
      { "NominalVoltageType": null, "CapacityWatts": 0 },
    ],
  }).power_supply()
  guard modern.modern_input_ranges() is Value([Value(c), Value(d), Value(e)]) else {
    fail("expected ordered standalone ranges")
  }
  assert_true(c.nominal_voltage_type is Value("FutureNominal") && c.capacity_watts is Value(725.5))
  assert_true(d.nominal_voltage_type is Missing && d.capacity_watts is Missing)
  assert_true(e.nominal_voltage_type is Null && e.capacity_watts is Value(0.0))
  assert_true(modern.legacy_input_ranges() is Missing)
}

///|
test "both forms distinguish absent, null and empty declared input ranges" {
  for i, body in ([{}, { "InputRanges": null }, { "InputRanges": [] }] : Array[Json]) {
    let legacy = parse_powersupply(body, None).legacy_input_ranges()
    let modern = parse_resource("/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/1", body)
      .power_supply().modern_input_ranges()
    match i {
      0 => assert_true(legacy is Missing && modern is Missing)
      1 => assert_true(legacy is Null && modern is Null)
      _ => assert_true(legacy is Value([]) && modern is Value([]))
    }
  }
}

///|
test "power supply redundancy distinguishes unreported and empty groups and member links" {
  let power = "/redfish/v1/Chassis/rack/PowerSubsystem"
  assert_true(parse_resource(power, {}).power_supply_redundancy() is Missing)
  assert_true(
    parse_resource(power, { "PowerSupplyRedundancy": null }).power_supply_redundancy()
    is Null,
  )
  assert_true(
    parse_resource(power, { "PowerSupplyRedundancy": [] }).power_supply_redundancy()
    is Value([]),
  )
  let resource = parse_resource(power, {
    "PowerSupplyRedundancy": [
      {},
      { "RedundancyGroup": null },
      { "RedundancyGroup": [] },
    ],
  })
  guard resource.power_supply_redundancy()
    is Value([missing, unavailable, empty]) else {
    fail("expected three distinct reported groups")
  }
  assert_true(
    missing.member_links is Missing &&
    unavailable.member_links is Null &&
    empty.member_links is Value([]),
  )
}

///|
async test "absent or null power inventory links make no requests and empty pages have no member reads" {
  let rack = "/redfish/v1/Chassis/rack"
  let subsystem = rack + "/PowerSubsystem"
  let supplies = subsystem + "/PowerSupplies"
  let snapshot = Client::from_inventory(Map([(supplies, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  assert_true(client.power_subsystem(parse_resource(rack, {})) is Missing)
  assert_true(
    client.power_subsystem(parse_resource(rack, { "PowerSubsystem": null }))
    is Null,
  )
  let unreported : Array[Json] = [{}, { "PowerSupplies": null }]
  for json in unreported {
    let found = client.list_power_supplies(parse_resource(subsystem, json))
    assert_true(found.items is Null && found.failures.is_empty())
  }
  assert_true(reads.is_empty())
  let parent = parse_resource(subsystem, {
    "PowerSupplies": { "@odata.id": Json::string(supplies) },
  })
  let empty = client.list_power_supplies(parent)
  assert_true(empty.items is Null && empty.failures.is_empty())
  assert_eq(reads, [supplies])
}

///|
async test "strict and partial supply inventories preserve unreported and zero rated capacity" {
  let power = "/redfish/v1/Chassis/rack/PowerSubsystem"
  let supplies = power + "/PowerSupplies"
  let a = supplies + "/A"
  let b = supplies + "/B"
  let c = supplies + "/C"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let client = Client::from_inventory(
    Map([
      (supplies, { "Members": [link(a), link(b), link(c)] }),
      (a, { "Id": "A", "InputRanges": [{ "CapacityWatts": 900 }] }),
      (b, { "Id": "B", "PowerCapacityWatts": null }),
      (c, { "Id": "C", "PowerCapacityWatts": 0 }),
    ]),
  )
  let subsystem = parse_resource(power, { "PowerSupplies": link(supplies) })
  let partial = client.list_power_supplies(subsystem)
  assert_true(partial.failures.is_empty())
  for field in [partial.items, client.power_supplies(subsystem)] {
    guard field is Value([absent, unavailable, zero]) else {
      fail("expected three supplies")
    }
    assert_true(absent.power_capacity_watts is Missing)
    assert_true(unavailable.power_capacity_watts is Null)
    assert_eq(zero.power_capacity_watts.value(), Some(0.0))
  }
}

///|
test "embedded supply annotations retain exact counts independently of links and health" {
  let uri = "/redfish/v1/Chassis/rack/Power"
  let json = @json.parse(
    (
      #|{"Redundancy@odata.count":42,"PowerSupplies":[
      #| {"RelatedItem@odata.count":9007199254740993,"RelatedItem":[{"@odata.id":"/redfish/v1/Chassis/rack"}],"Redundancy@odata.count":0,"Status":{"Health":"Warning"}},
      #| {"RelatedItem@odata.count":0,"Redundancy@odata.count":9223372036854775807,"Redundancy":[],"Status":{"Health":"Warning"}},
      #| {"RelatedItem":[],"Redundancy@odata.count":null},
      #| {"RelatedItem@odata.count":null,"Redundancy":[]}]}
    ),
    preserve_number_repr=true,
  )
  guard parse_resource(uri, json).power().power_supplies is Value([a, b, c, d]) else {
    fail("expected four embedded members")
  }
  assert_true(a.related_item_count() is Value(9007199254740993L) && a.redundancy_count() is Value(0L))
  assert_true(b.related_item_count() is Value(0L) && b.redundancy_count() is Value(9223372036854775807L))
  assert_true(c.related_item_count() is Missing && c.redundancy_count() is Null)
  assert_true(d.related_item_count() is Null && d.redundancy_count() is Missing)
  let standalone = parse_resource(uri + "Subsystem/PowerSupplies/2", {
    "RelatedItem@odata.count": 7, "Redundancy@odata.count": 8,
  }).power_supply()
  assert_true(standalone.related_item_count() is Missing && standalone.redundancy_count() is Missing)
}

///|
test "a supply count without the original large integer token cannot silently round" {
  let uri = "/redfish/v1/Chassis/rack/Power"
  let json : Json = {
    "PowerSupplies": [{ "RelatedItem@odata.count": Json::number(9007199254740992.0) }],
  }
  guard parse_resource(uri, json).power().power_supplies is Value([supply]) else {
    fail("expected an embedded member")
  }
  try supply.related_item_count() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an inexact count to be rejected")
  }
}
