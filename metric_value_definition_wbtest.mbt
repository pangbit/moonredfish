///|
async test "legacy sample definition navigation uses only explicit links" {
  let report = "/redfish/v1/TelemetryService/Archive/current/B"
  let legacy = "/redfish/v1/TelemetryService/MetricCatalog/legacy/source"
  let missing = "/redfish/v1/TelemetryService/MetricCatalog/legacy/unavailable"
  let pointer = "/redfish/v1/Chassis/rack/Sensors/flow#/Reading"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        legacy,
        {
          "Id": "legacy-source",
          "MetricType": "Gauge",
          "MetricDataType": "Decimal",
          "Units": "Cel",
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let saved = parse_resource(report, {
    "MetricValues": [
      {
        "MetricId": "reported-id",
        "MetricProperty": Json::string(pointer),
        "MetricDefinition": link(legacy),
      },
      { "MetricId": "reported-id", "MetricProperty": Json::string(pointer) },
      { "MetricProperty": Json::string(pointer) },
      { "MetricDefinition": null },
      { "MetricDefinition": link(missing) },
    ],
  }).metric_report()
  guard saved.metric_values
    is Value([both, modern, source, explicit_null, unavailable]) else {
    fail("expected sample data as supplied")
  }
  assert_eq(both.metric_id.value(), Some("reported-id"))
  assert_eq(both.metric_property.value(), Some(pointer))
  assert_eq(both.metric_definition_link().value(), Some(legacy))
  assert_true(modern.metric_definition_link() is Missing)
  assert_true(modern.metric_definition(client) is Missing)
  assert_true(source.metric_definition(client) is Missing)
  assert_true(explicit_null.metric_definition(client) is Null)
  assert_eq(reads, [])
  guard both.metric_definition(client) is Value(definition) else {
    fail("expected only the explicitly linked legacy definition")
  }
  assert_eq(definition.resource.uri, legacy)
  assert_eq(definition.resource.id, Some("legacy-source"))
  assert_eq(definition.units.value(), Some("Cel"))
  try unavailable.metric_definition(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected unavailable explicit definition to report 404")
  }
  assert_eq(reads, [legacy, missing])
}

///|
test "a malformed legacy link does not hide the metric sample or derive a path" {
  let report = "/redfish/v1/TelemetryService/Archive/current/B"
  let saved = parse_resource(report, {
    "MetricValues": [
      {
        "MetricId": "untouched",
        "MetricValue": "0",
        "MetricDefinition": "not an object",
      },
    ],
  }).metric_report()
  guard saved.metric_values is Value([metric]) else {
    fail("expected locally decoded sample")
  }
  assert_eq(metric.value.value(), Some("0"))
  try metric.metric_definition_link() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected invalid legacy link declaration")
  }
}
