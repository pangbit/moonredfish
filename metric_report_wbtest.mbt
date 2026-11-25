///|
async test "inline telemetry reports retain exact ordered values without member requests" {
  let root = "/redfish/v1/"
  let service = root + "TelemetryService"
  let collection = service + "/Archive/current"
  let next = collection + "?$skiptoken=second"
  let first = collection + "/B"
  let unavailable = collection + "/unclassified"
  let last = collection + "/A"
  let definition = service + "/Policy/definitions/d1"
  let property = "/redfish/v1/Chassis/rack/Sensors/flow#/Reading"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let expanded : Json = {
    "@odata.id": Json::string(first),
    "Id": "B",
    "Timestamp": "2026-01-06T10:00:00Z",
    "MetricReportDefinition": link(definition),
    "MetricValues": [
      {
        "MetricId": "counter",
        "MetricProperty": Json::string(property),
        "MetricValue": "9007199254740993",
        "Timestamp": "2026-01-06T09:02:00Z",
      },
      {
        "MetricId": "counter",
        "MetricProperty": Json::string(property),
        "MetricValue": "9007199254740992",
        "Timestamp": "2026-01-06T09:00:00Z",
      },
      {
        "MetricId": "null-text",
        "MetricValue": "null",
        "Timestamp": "2026-01-06T09:01:00Z",
      },
      { "MetricId": "json-null", "MetricValue": null, "Timestamp": null },
      { "MetricId": "not-reported" },
      { "MetricId": "array", "MetricValue": "[0,null]" },
      { "MetricId": "enabled", "MetricValue": "false" },
    ],
  }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "TelemetryService": link(service) }),
      (service, { "ServiceEnabled": false, "MetricReports": link(collection) }),
      (
        collection,
        {
          "Members": [expanded, link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (
        next,
        {
          "Members": [
            {
              "@odata.id": Json::string(last),
              "Id": "A",
              "Timestamp": null,
              "MetricValues": [],
            },
          ],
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
  guard client.telemetry_service(client.service_root()) is Value(telemetry) else {
    fail("expected an advertised telemetry service")
  }
  assert_eq(reads, [root, service])
  let inventory = telemetry.metric_report_entries(client)
  guard inventory.items
    is Value(
      [
        { uri: b_uri, inline_report: Value(b), },
        bare,
        { uri: a_uri, inline_report: Value(a), },
      ]
    ) &&
    b.metric_values
    is Value([counter, duplicate, literal, empty, absent, array, enabled]) else {
    fail(
      "expected available reports in service order and ordered metric values",
    )
  }
  assert_eq([b_uri, bare.uri, a_uri], [first, unavailable, last])
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_true(bare.inline_report is Missing)
  assert_eq(b.timestamp.value(), Some("2026-01-06T10:00:00Z"))
  assert_eq(b.metric_report_definition_uri.value(), Some(definition))
  assert_eq(counter.metric_id.value(), Some("counter"))
  assert_eq(counter.metric_property.value(), Some(property))
  assert_eq(counter.timestamp.value(), Some("2026-01-06T09:02:00Z"))
  assert_eq(counter.value.value(), Some("9007199254740993"))
  assert_eq(duplicate.metric_id.value(), counter.metric_id.value())
  assert_eq(duplicate.metric_property.value(), counter.metric_property.value())
  assert_eq(duplicate.timestamp.value(), Some("2026-01-06T09:00:00Z"))
  assert_eq(duplicate.value.value(), Some("9007199254740992"))
  assert_eq(literal.timestamp.value(), Some("2026-01-06T09:01:00Z"))
  assert_true(
    literal.value is Value("null") &&
    empty.value is Null &&
    absent.value is Missing,
  )
  assert_true(empty.timestamp is Null && absent.timestamp is Missing)
  assert_eq(array.value.value(), Some("[0,null]"))
  assert_eq(enabled.value.value(), Some("false"))
  assert_true(a.metric_values is Value([]) && a.timestamp is Null)
  assert_true(inventory.failures.is_empty())
  assert_eq(reads, [root, service, collection, next])
  assert_eq(
    parse_resource(first, expanded).metric_report().timestamp.value(),
    b.timestamp.value(),
  )
}

///|
async test "unadvertised report collections do not cause a fallback request" {
  let uri = "/redfish/v1/TelemetryService"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  for json in [({} : Json), { "MetricReports": null }] {
    let reports = parse_resource(uri, json)
      .telemetry_service()
      .metric_report_entries(client)
    assert_true(reports.items is Null && reports.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "metric report parser does not coerce raw numeric or boolean JSON into text" {
  let uri = "/redfish/v1/TelemetryService/Archive/current/A"
  assert_true(parse_resource(uri, {}).metric_report().metric_values is Missing)
  assert_true(
    parse_resource(uri, { "MetricValues": null }).metric_report().metric_values
    is Null,
  )
  for
    payload in [
      ({ "MetricValues": [{ "MetricValue": 1 }] } : Json),
      { "MetricValues": [{ "MetricValue": true }] },
      { "MetricValues": [{ "Timestamp": 123 }] },
      { "MetricValues": [{ "MetricProperty": {} }] },
    ] {
    try parse_resource(uri, payload).metric_report() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed metric data to fail")
    }
  }
}
