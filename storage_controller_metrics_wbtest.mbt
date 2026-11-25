///|
async test "storage controller metrics follow the declared controller rather than the storage or volume" {
  let volume = "/redfish/v1/Systems/rack/Storage/array/Volumes/raid"
  let controller = "/redfish/v1/Systems/rack/Storage/array/Controllers/B"
  let metrics = controller + "/Telemetry/errors"
  let body = @json.parse(
    (
      #|{"Id":"errors","CorrectableECCErrorCount":9007199254740993,"UncorrectableECCErrorCount":0,
      #|"CorrectableParityErrorCount":9223372036854775807,"UncorrectableParityErrorCount":null,
      #|"LifetimeStartDateTime":"2025-01-01T00:00:00Z","NVMeSMART":{"AvailableSparePercent":99}}
    ),
    preserve_number_repr=true,
  )
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (volume, { "Links": { "Controllers": [link(controller)] } }),
      (
        controller,
        {
          "Id": "B",
          "Metrics": link(metrics),
          "Status": { "State": "Enabled" },
        },
      ),
      (metrics, body),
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
  let parent = client.get(volume).volume()
  guard parent.controllers(client).items is Value([unit]) &&
    unit.metrics(client) is Value(result) else {
    fail("expected controller and its advertised metrics")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(result.correctable_ecc_error_count.value(), Some(9007199254740993L))
  assert_eq(result.uncorrectable_ecc_error_count.value(), Some(0L))
  assert_eq(
    result.correctable_parity_error_count.value(),
    Some(9223372036854775807L),
  )
  assert_true(result.uncorrectable_parity_error_count is Null)
  assert_true(result.state_change_count is Missing)
  assert_eq(
    result.lifetime_start_datetime.value(),
    Some("2025-01-01T00:00:00Z"),
  )
  assert_true(
    result.resource.json
    is { "NVMeSMART": { "AvailableSparePercent": Number(99.0, ..), .. }, .. },
  )
  assert_eq(
    client.get_storage_controller_metrics(metrics).resource.uri,
    metrics,
  )
  assert_eq(reads, [volume, controller, metrics, metrics])
}

///|
async test "controller metrics distinguish absent, null, and once-only inline counters" {
  let controller = "/redfish/v1/Systems/rack/Storage/array/Controllers/B"
  let metrics = controller + "/Telemetry/errors"
  let snapshot = Client::from_inventory(Map([]))
  assert_true(
    parse_resource(controller, {}).storage_controller().metrics(snapshot)
    is Missing,
  )
  let unavailable = parse_resource(controller, { "Metrics": null }).storage_controller()
  assert_true(unavailable.metrics(snapshot) is Null)
  let unit = parse_resource(controller, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "snapshot",
      "StateChangeCount": 0,
    },
  }).storage_controller()
  guard unit.metrics(snapshot) is Value(result) else {
    fail("expected inline counters")
  }
  assert_eq(result.state_change_count.value(), Some(0L))
  try unit.metrics(snapshot) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the following lookup to read the advertised URI")
  }
}

///|
test "controller error counters reject fractional and overflowing wire integers" {
  let metrics = "/redfish/v1/Systems/rack/Storage/array/Controllers/B/Metrics"
  for
    raw in [
      "{\"CorrectableECCErrorCount\":9223372036854775808}", "{\"UncorrectableECCErrorCount\":2.5}",
      "{\"StateChangeCount\":\"1\"}",
    ] {
    let body = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(metrics, body).storage_controller_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid controller counters to fail")
    }
  }
}
