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
