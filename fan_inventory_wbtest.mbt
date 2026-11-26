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
