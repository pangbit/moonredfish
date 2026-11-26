///|
async test "paginated fan inventory keeps unavailable readings and reports a missing member" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let fans = thermal + "/Fans"
  let next = fans + "?$skip=2"
  let first = fans + "/B"
  let missing = fans + "/unavailable"
  let last = fans + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (
        thermal,
        {
          "Fans": link(fans),
          "Status": {
            "State": "Enabled",
            "Health": "Warning",
            "HealthRollup": "Critical",
          },
          "CoolantConnectorRedundancy": [
            {
              "GroupName": "Supply",
              "Status": { "Health": "Critical" },
              "RedundancyGroup": [
                link(thermal + "/CoolantConnectors/B"),
                link(thermal + "/CoolantConnectors/A"),
              ],
            },
          ],
          "FanRedundancy": [
            {
              "GroupName": "Exhaust",
              "RedundancyType": "NPlusM",
              "MinNeededInGroup": 2,
              "Status": { "Health": "OK" },
              "RedundancyGroup": [
                link(last),
                link(missing),
                link(first),
                link(fans + "/C"),
              ],
            },
          ],
        },
      ),
      (
        fans,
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
          "SpeedPercent": {
            "Reading": null,
            "DataSourceUri": Json::string(rack + "/Sensors/tach"),
          },
          "Status": { "Health": "OK" },
        },
      ),
      (last, { "Id": "A", "Status": { "Health": "Warning" } }),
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
  guard client.thermal_subsystem(client.get(rack)) is Value(subsystem) else {
    fail("expected the chassis thermal subsystem")
  }
  let view = subsystem.thermal_subsystem()
  guard view.status is Value(own) &&
    view.coolant_connector_redundancy is Value([supply]) &&
    supply.status is Value(group_status) else {
    fail("expected separate subsystem and connector group reports")
  }
  assert_true(
    own.state is Value("Enabled") &&
    own.health is Value("Warning") &&
    own.health_rollup is Value("Critical"),
  )
  assert_true(
    supply.group_name is Value("Supply") &&
    group_status.health is Value("Critical"),
  )
  assert_eq(
    supply.member_links.value(),
    Some([thermal + "/CoolantConnectors/B", thermal + "/CoolantConnectors/A"]),
  )
  assert_eq(reads, [rack, thermal])
  let result = client.list_fans(subsystem)
  guard subsystem.fan_redundancy() is Value([group]) else {
    fail("expected the declared group")
  }
  assert_eq(group.group_name.value(), Some("Exhaust"))
  assert_eq(
    group.member_links.value(),
    Some([last, missing, first, fans + "/C"]),
  )
  guard group.status is Value(group_status) else {
    fail("expected group status")
  }
  assert_eq(group_status.health.value(), Some("OK"))
  guard result.items is Value([b, a]) else {
    fail("expected two readable fans")
  }
  assert_eq([b.id.value(), a.id.value()], [Some("B"), Some("A")])
  guard b.speed_percent is Value(speed) else { fail("expected speed excerpt") }
  assert_true(speed.reading is Null && a.speed_percent is Missing)
  guard b.status is Value(status_b) && a.status is Value(status_a) else {
    fail("expected reported health for both fans")
  }
  assert_eq([status_b.health.value(), status_a.health.value()], [
    Some("OK"),
    Some("Warning"),
  ])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, thermal, fans, next, first, missing, last])
  try client.fans(subsystem) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict reader to raise 404")
  }
}

///|
test "thermal subsystem preserves all four fan override reports" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let bodies : Array[Json] = [
    {
      "Fans": { "@odata.id": "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans" },
      "Status": { "Health": "Warning" },
    },
    { "FansFullSpeedOverrideEnable": null, "Status": { "Health": "Warning" } },
    { "FansFullSpeedOverrideEnable": false, "Status": { "Health": "Warning" } },
    { "FansFullSpeedOverrideEnable": true, "Status": { "Health": "Warning" } },
  ]
  let reports = bodies.map(body => {
    parse_resource(uri, body)
    .thermal_subsystem()
    .fans_full_speed_override_enable()
  })
  assert_true(reports is [Missing, Null, Value(false), Value(true)])
}

///|
test "thermal subsystem reports keep missing, null and empty connector groups distinct" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let missing = parse_resource(uri, {
    "FanRedundancy": [{ "Status": { "Health": "Critical" } }],
    "CoolantConnectors": {
      "@odata.id": "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors",
    },
  }).thermal_subsystem()
  assert_true(
    missing.status is Missing && missing.coolant_connector_redundancy is Missing,
  )
  let unavailable = parse_resource(uri, {
    "Status": null,
    "CoolantConnectorRedundancy": null,
  }).thermal_subsystem()
  assert_true(
    unavailable.status is Null &&
    unavailable.coolant_connector_redundancy is Null,
  )
  let empty = parse_resource(uri, {
    "Status": { "State": null },
    "CoolantConnectorRedundancy": [],
  }).thermal_subsystem()
  assert_true(empty.coolant_connector_redundancy is Value([]))
  guard empty.status is Value(s) else { fail("expected partial status") }
  assert_true(
    s.state is Null && s.health is Missing && s.health_rollup is Missing,
  )
  let groups = parse_resource(uri, {
      "CoolantConnectorRedundancy": [
        {},
        { "RedundancyGroup": null, "Status": null },
        { "RedundancyGroup": [], "Status": { "Health": "FutureHealth" } },
      ],
    }).thermal_subsystem().coolant_connector_redundancy
  guard groups is Value([a, b, c]) && c.status is Value(h) else {
    fail("expected three declared groups")
  }
  assert_true(a.member_links is Missing && a.status is Missing)
  assert_true(b.member_links is Null && b.status is Null)
  assert_true(c.member_links is Value([]) && h.health is Value("FutureHealth"))
}

///|
test "fan redundancy preserves unreported and empty membership independently of group metadata" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  assert_true(parse_resource(thermal, {}).fan_redundancy() is Missing)
  assert_true(
    parse_resource(thermal, { "FanRedundancy": null }).fan_redundancy() is Null,
  )
  assert_true(
    parse_resource(thermal, { "FanRedundancy": [] }).fan_redundancy()
    is Value([]),
  )
  let subsystem = parse_resource(thermal, {
    "FanRedundancy": [
      {
        "ActiveRedundancyGroup": [
          { "@odata.id": "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1" },
        ],
      },
      { "RedundancyGroup": null, "Status": null },
      {
        "GroupName": "Intake",
        "RedundancyGroup": [],
        "Status": { "State": "Enabled" },
      },
    ],
  })
  guard subsystem.fan_redundancy() is Value([missing, unavailable, empty]) else {
    fail("expected three groups")
  }
  assert_true(
    missing.member_links is Missing &&
    missing.group_name is Missing &&
    missing.status is Missing,
  )
  assert_true(unavailable.member_links is Null && unavailable.status is Null)
  assert_true(
    empty.member_links is Value([]) && empty.group_name is Value("Intake"),
  )
  guard empty.status is Value(status) else { fail("expected status") }
  assert_true(status.health is Missing && status.state is Value("Enabled"))
}

///|
async test "unadvertised cooling links issue no reads and an empty fan collection reads its page" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let fans = thermal + "/Fans"
  let snapshot = Client::from_inventory(Map([(fans, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  assert_true(client.thermal_subsystem(parse_resource(rack, {})) is Missing)
  assert_true(
    client.thermal_subsystem(parse_resource(rack, { "ThermalSubsystem": null }))
    is Null,
  )
  let unreported : Array[Json] = [{}, { "Fans": null }]
  for json in unreported {
    let result = client.list_fans(parse_resource(thermal, json))
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(reads.is_empty())
  let subsystem = parse_resource(thermal, {
    "Fans": { "@odata.id": Json::string(fans) },
  })
  let empty = client.list_fans(subsystem)
  assert_true(empty.items is Null && empty.failures.is_empty())
  assert_eq(reads, [fans])
}

///|
test "standalone fan retains rotor ratings, secondary observations and power" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
  let partial = parse_resource(uri, {
    "RatedSpeedRPM": 6000, "RatedSecondarySpeedRPM": 4000, "SpeedPercent": { "Reading": 50 },
    "SecondarySpeedPercent": { "Reading": 25.3125 }, "PowerWatts": { "Reading": 0 },
  }).fan()
  assert_true(partial.rated_speed_rpm() is Value(6000L))
  assert_true(partial.rated_secondary_speed_rpm() is Value(4000L))
  guard partial.secondary_speed_percent() is Value(speed) else { fail("missing secondary excerpt") }
  assert_true(speed.sensor.reading is Value(25.3125) && speed.speed_rpm is Missing)
  assert_true(partial.power_watts() is Value({ sensor: { reading: Value(0.0), .. }, .. }))

  let measured = parse_resource(uri, {
    "SecondarySpeedPercent": { "SpeedRPM": 1012.5 }, "PowerWatts": { "Reading": null },
  }).fan()
  assert_true(measured.rated_speed_rpm() is Missing && measured.rated_secondary_speed_rpm() is Missing)
  assert_true(measured.secondary_speed_percent() is Value({ sensor: { reading: Missing, .. }, speed_rpm: Value(1012.5) }))
  assert_true(measured.power_watts() is Value({ sensor: { reading: Null, .. }, .. }))

  let unavailable = parse_resource(uri, {
    "RatedSpeedRPM": null, "RatedSecondarySpeedRPM": 0,
    "SecondarySpeedPercent": null, "PowerWatts": {},
  }).fan()
  assert_true(unavailable.rated_speed_rpm() is Null && unavailable.rated_secondary_speed_rpm() is Value(0L))
  assert_true(unavailable.secondary_speed_percent() is Null)
  assert_true(unavailable.power_watts() is Value({ sensor: { reading: Missing, .. }, .. }))

  let embedded = parse_resource("/redfish/v1/Chassis/rack/Thermal", {
    "Fans": [{ "MemberId": "1", "Reading": 1750, "ReadingUnits": "RPM" }],
  }).thermal()
  guard embedded.fans is Value([legacy]) else { fail("missing embedded fan") }
  assert_true(legacy.reading is Value(1750.0))
  assert_true(legacy.rated_speed_rpm() is Missing && legacy.rated_secondary_speed_rpm() is Missing)
  assert_true(legacy.secondary_speed_percent() is Missing && legacy.power_watts() is Missing)
}

///|
test "standalone fan asset strings preserve their own values and presence" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
  let fan = parse_resource(uri, {
    "Id": "1", "Name": "Fan module", "Manufacturer": "", "Model": null,
    "PartNumber": "00061-P", "SerialNumber": "000019-FAN-DEMO",
  }).fan()
  assert_true(fan.manufacturer() is Value("") && fan.model() is Null)
  assert_true(fan.part_number() is Value("00061-P") && fan.spare_part_number() is Missing)
  assert_true(fan.serial_number() is Value("000019-FAN-DEMO"))
  let alternate = parse_resource(uri, { "SparePartNumber": "00061-S", "SerialNumber": null }).fan()
  assert_true(alternate.part_number() is Missing && alternate.spare_part_number() is Value("00061-S"))
  assert_true(alternate.serial_number() is Null)

  let thermal = parse_resource("/redfish/v1/Chassis/rack/Thermal", {
    "Fans": [{
      "MemberId": "1", "Manufacturer": "Legacy supplier", "Model": "Legacy fan",
      "PartNumber": "legacy-part", "SparePartNumber": "legacy-spare", "SerialNumber": "legacy-demo",
    }],
  }).thermal()
  guard thermal.fans is Value([legacy]) else { fail("missing legacy fan") }
  assert_true(legacy.manufacturer() is Missing && legacy.model() is Missing)
  assert_true(legacy.part_number() is Missing && legacy.spare_part_number() is Missing)
  assert_true(legacy.serial_number() is Missing)
}

///|
test "standalone fan dimensions, context and replacement flags retain their own fields" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
  let reported = parse_resource(uri, {
    "FanDiameterMm": 0, "PhysicalContext": "FutureFanRegion",
    "Replaceable": true, "HotPluggable": false,
  }).fan()
  assert_true(reported.diameter_mm() is Value(0UL))
  assert_true(reported.physical_context() is Value("FutureFanRegion"))
  assert_true(reported.replaceable() is Value(true) && reported.hot_pluggable() is Value(false))

  let sparse = parse_resource(uri, {
    "Replaceable": false, "SpeedPercent": { "Reading": 80 }, "Status": { "Health": "OK" },
    "Location": { "PartLocation": { "ServiceLabel": "Front tray" } },
  }).fan()
  assert_true(sparse.diameter_mm() is Missing && sparse.physical_context() is Missing)
  assert_true(sparse.replaceable() is Value(false) && sparse.hot_pluggable() is Missing)
  let hot_only = parse_resource(uri, { "HotPluggable": true }).fan()
  assert_true(hot_only.replaceable() is Missing && hot_only.hot_pluggable() is Value(true))
  let unknown = parse_resource(uri, {
    "FanDiameterMm": null, "PhysicalContext": null, "Replaceable": null, "HotPluggable": null,
  }).fan()
  assert_true(unknown.diameter_mm() is Null && unknown.physical_context() is Null)
  assert_true(unknown.replaceable() is Null && unknown.hot_pluggable() is Null)

  let thermal = parse_resource("/redfish/v1/Chassis/rack/Thermal", {
    "Fans": [{ "MemberId": "1", "PhysicalContext": "Intake", "HotPluggable": true }],
  }).thermal()
  guard thermal.fans is Value([legacy]) else { fail("missing embedded fan") }
  assert_true(legacy.diameter_mm() is Missing && legacy.physical_context() is Missing)
  assert_true(legacy.replaceable() is Missing && legacy.hot_pluggable() is Missing)
}

///|
test "standalone fan locator state is read from the selected resource" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
  for active in [true, false] {
    let fan = parse_resource(uri, { "LocationIndicatorActive": Json::boolean(active) }).fan()
    assert_eq(fan.location_indicator_active().value(), Some(active))
  }
  let missing = parse_resource(uri, { "IndicatorLED": "Lit" }).fan()
  assert_true(missing.location_indicator_active() is Missing)
  let unset = parse_resource(uri, { "LocationIndicatorActive": null }).fan()
  assert_true(unset.location_indicator_active() is Null)
  let thermal = parse_resource("/redfish/v1/Chassis/rack/Thermal", {
    "Fans": [{ "MemberId": "1", "IndicatorLED": "Lit", "LocationIndicatorActive": true }],
  }).thermal()
  guard thermal.fans is Value([embedded]) else { fail("expected an embedded fan") }
  assert_true(embedded.location_indicator_active() is Missing)
}
