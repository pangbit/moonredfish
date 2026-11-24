///|
fn root_chassis_fixture() -> Client raise RedfishError {
  Client::from_inventory({
    "/redfish/v1/": { "Chassis": { "@odata.id": "/redfish/v1/Chassis" } },
    "/redfish/v1/Chassis": {
      "Members": [
        { "@odata.id": "/redfish/v1/Chassis/unavailable" },
        { "@odata.id": "/redfish/v1/Chassis/B" },
      ],
      "Members@odata.nextLink": "/redfish/v1/Chassis?$skip=2",
    },
    "/redfish/v1/Chassis?$skip=2": {
      "Members": [{ "@odata.id": "/redfish/v1/Chassis/A" }],
    },
    "/redfish/v1/Chassis/B": {
      "Id": "B",
      "Status": { "Health": "OK" },
      "Sensors": { "@odata.id": "/redfish/v1/Chassis/B/Sensors" },
    },
    "/redfish/v1/Chassis/A": { "Id": "A" },
    "/redfish/v1/Chassis/B/Sensors": {
      "Members": [{ "@odata.id": "/redfish/v1/Chassis/B/Sensors/inlet" }],
    },
    "/redfish/v1/Chassis/B/Sensors/inlet": {
      "Id": "inlet",
      "ReadingType": "Temperature",
      "Reading": 23.5,
      "ReadingUnits": "Cel",
    },
  })
}

///|
async test "strict chassis discovery raises the first member 404" {
  let client = root_chassis_fixture()
  try client.chassis() catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict chassis discovery to fail")
  }
}

///|
async test "chassis discovery retains the readable environment after the first member returns 404" {
  let client = root_chassis_fixture()
  let root = client.service_root()
  let result = client.list_chassis(root)
  guard result.items is Value([first, last]) else {
    fail("expected two readable chassis")
  }
  assert_eq(first.resource.uri, "/redfish/v1/Chassis/B")
  assert_eq(last.resource.uri, "/redfish/v1/Chassis/A")
  assert_eq(result.failures.length(), 1)
  assert_true(
    result.failures.get("/redfish/v1/Chassis/unavailable")
    is Some(HttpStatus(404)),
  )
  guard first.status is Value(status) else { fail("expected chassis health") }
  assert_eq(status.health.value(), Some("OK"))
  let sensors = first.sensors(client)
  assert_true(sensors.failures.is_empty())
  guard sensors.items is Value([inlet]) else {
    fail("expected the inlet sensor")
  }
  assert_eq(inlet.resource.id, Some("inlet"))
  assert_eq(inlet.reading_type.value(), Some("Temperature"))
  assert_eq(inlet.reading.value(), Some(23.5))
  assert_eq(inlet.reading_units.value(), Some("Cel"))
  let limited = { ..client, max_pages: 1, }
  let partial = limited.list_chassis(root)
  guard partial.items is Value([only]) else {
    fail("expected one readable chassis on page one")
  }
  assert_eq(only.resource.id, Some("B"))
  assert_eq(partial.failures.length(), 2)
  assert_true(partial.failures.get("/redfish/v1/Chassis") is Some(PageLimit))
  assert_true(
    partial.failures.get("/redfish/v1/Chassis/unavailable")
    is Some(HttpStatus(404)),
  )
}

///|
async test "chassis discovery distinguishes absent, empty and unavailable collections" {
  let empty = "/redfish/v1/Chassis/empty"
  let missing = "/redfish/v1/Chassis/missing"
  let calls = []
  let client = drive_volume_fixture(
    Map([(empty, (200, "{\"Members\":[]}")), (missing, (404, "{}"))]),
    calls,
  )
  let roots : Array[Json] = [{}, { "Chassis": null }]
  for body in roots {
    let result = client.list_chassis(parse_resource(DefaultServiceRoot, body))
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
  assert_true(calls.is_empty())
  let root = parse_resource(DefaultServiceRoot, {
    "Chassis": { "@odata.id": @json.to_json(empty) },
  })
  let result = client.list_chassis(root)
  assert_true(result.items is Null)
  assert_true(result.failures.is_empty())
  assert_eq(calls, [empty])
  let root = parse_resource(DefaultServiceRoot, {
    "Chassis": { "@odata.id": @json.to_json(missing) },
  })
  let result = client.list_chassis(root)
  assert_true(result.items is Null)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(calls, [empty, missing])
}
