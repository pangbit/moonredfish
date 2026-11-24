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
      (thermal, { "Fans": link(fans) }),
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
  let result = client.list_fans(subsystem)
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
