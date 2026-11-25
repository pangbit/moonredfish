///|
async test "metric definitions preserve declared units and types while never fetching their values" {
  let root = "/redfish/v1/"
  let service = root + "TelemetryService"
  let defs = service + "/MetricCatalog/current"
  let next = defs + "?$skiptoken=second"
  let calculated = defs + "/temperature"
  let unavailable = defs + "/unavailable"
  let status = defs + "/state"
  let property = "/redfish/v1/Chassis/{Rack}/Sensors/inlet#/Reading"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "TelemetryService": link(service) }),
      (service, { "MetricDefinitions": link(defs) }),
      (
        defs,
        {
          "Members": [link(calculated), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(status)] }),
      (
        calculated,
        {
          "Id": "temperature",
          "MetricType": "Gauge",
          "MetricDataType": "Decimal",
          "Implementation": "Calculated",
          "Units": "Cel",
          "IsLinear": false,
          "Precision": 0,
          "PhysicalContext": "Intake",
          "SensingInterval": "PT0.5S",
          "CalculationAlgorithm": "Average",
          "CalculationParameters": [{ "SourceMetric": Json::string(property) }],
        },
      ),
      (
        status,
        {
          "Id": "state",
          "MetricType": "Discrete",
          "MetricDataType": "Enumeration",
          "Implementation": "VendorMeter",
          "Precision": null,
          "Units": null,
          "MetricProperties": [Json::string(property)],
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  guard client.telemetry_service(client.service_root()) is Value(telemetry) else {
    fail("expected an advertised telemetry service")
  }
  assert_eq(telemetry.metric_definitions_link().value(), Some(defs))
  assert_eq(reads, [root, service])
  let inventory = telemetry.metric_definitions(client)
  guard inventory.items is Value([temperature, state]) else {
    fail("expected the two readable definitions in collection order")
  }
  assert_eq([temperature.resource.uri, state.resource.uri], [calculated, status])
  assert_eq(temperature.metric_type.value(), Some("Gauge"))
  assert_eq(temperature.metric_data_type.value(), Some("Decimal"))
  assert_eq(temperature.implementation.value(), Some("Calculated"))
  assert_eq(temperature.units.value(), Some("Cel"))
  assert_eq(temperature.is_linear.value(), Some(false))
  assert_eq(temperature.precision.value(), Some(0L))
  assert_eq(temperature.physical_context.value(), Some("Intake"))
  assert_eq(temperature.sensing_interval.value(), Some("PT0.5S"))
  assert_eq(state.metric_type.value(), Some("Discrete"))
  assert_eq(state.metric_data_type.value(), Some("Enumeration"))
  assert_eq(state.implementation.value(), Some("VendorMeter"))
  assert_true(
    state.precision is Null && state.units is Null && state.is_linear is Missing,
  )
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [root, service, defs, next, calculated, unavailable, status])
  assert_eq(client.get_metric_definition(status).resource.uri, status)
}

///|
async test "missing or null metric definition links do not cause a fallback request" {
  let service = "/redfish/v1/TelemetryService"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let missing = parse_resource(service, {}).telemetry_service()
  let unreported = parse_resource(service, { "MetricDefinitions": null }).telemetry_service()
  assert_true(missing.metric_definitions_link() is Missing)
  assert_true(unreported.metric_definitions_link() is Null)
  for owner in [missing, unreported] {
    let result = owner.metric_definitions(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "metric definitions do not normalize unit case or coerce primitive metadata" {
  let path = "/redfish/v1/TelemetryService/MetricCatalog/current/state"
  let verbatim = parse_resource(path, {
    "Units": "kBy",
    "MetricDataType": "FutureType",
  }).metric_definition()
  assert_eq(verbatim.units.value(), Some("kBy"))
  assert_eq(verbatim.metric_data_type.value(), Some("FutureType"))
  for
    raw in [
      ({ "IsLinear": "false" } : Json),
      { "Precision": 0.25 },
      { "Units": 1 },
    ] {
    try parse_resource(path, raw).metric_definition() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected a typed metadata error")
    }
  }
}
