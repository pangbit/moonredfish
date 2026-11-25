///|
async test "telemetry definitions describe reported modes without reading or generating reports" {
  let root = "/redfish/v1/"
  let service = root + "TelemetryService"
  let defs = service + "/Policy/definitions"
  let next = defs + "?$skiptoken=second"
  let periodic = defs + "/d1"
  let absent = defs + "/unavailable"
  let on_request = defs + "/request"
  let archived = service + "/Archive/current/B"
  let generated = service + "/Archive/current/request"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "TelemetryService": link(service) }),
      (service, { "MetricReportDefinitions": link(defs) }),
      (
        defs,
        {
          "Members": [link(periodic), link(absent)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(on_request)] }),
      (
        periodic,
        {
          "Id": "d1",
          "MetricReportDefinitionType": "Periodic",
          "MetricReportDefinitionEnabled": false,
          "ReportUpdates": "AppendStopsWhenFull",
          "ReportTimespan": "PT10M",
          "Schedule": { "RecurrenceInterval": "PT5.25S", "MaxOccurrences": 0 },
          "MetricReport": link(archived),
          "Status": { "State": "Disabled", "Health": "OK" },
          "MetricProperties": [
            "/redfish/v1/Chassis/{Rack}/Sensors/outlet#/Reading",
          ],
          "Links": { "Triggers": [link(service + "/Triggers/ignored")] },
        },
      ),
      (
        on_request,
        {
          "Id": "request",
          "MetricReportDefinitionType": "OnRequest",
          "MetricReportDefinitionEnabled": null,
          "Schedule": null,
          "MetricReport": link(generated),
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
    fail("expected advertised telemetry service")
  }
  let inventory = telemetry.metric_report_definitions(client)
  guard inventory.items is Value([p, o]) &&
    p.schedule is Value(plan) &&
    p.status is Value(health) else {
    fail("expected independently typed definitions")
  }
  assert_eq([p.resource.uri, o.resource.uri], [periodic, on_request])
  assert_eq([p.definition_type.value(), o.definition_type.value()], [
    Some("Periodic"),
    Some("OnRequest"),
  ])
  assert_eq(p.enabled.value(), Some(false))
  assert_true(o.enabled is Null && o.schedule is Null && o.status is Missing)
  assert_eq(p.report_updates.value(), Some("AppendStopsWhenFull"))
  assert_eq(p.report_timespan.value(), Some("PT10M"))
  assert_eq(plan.recurrence_interval.value(), Some("PT5.25S"))
  assert_eq(plan.max_occurrences.value(), Some(0L))
  assert_eq(health.state.value(), Some("Disabled"))
  assert_eq([p.metric_report_uri.value(), o.metric_report_uri.value()], [
    Some(archived),
    Some(generated),
  ])
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(absent) is Some(HttpStatus(404)))
  assert_eq(reads, [root, service, defs, next, periodic, absent, on_request])
  let saved_report = parse_resource(archived, {
    "MetricReportDefinition": link(periodic),
  }).metric_report()
  guard saved_report.metric_report_definition(client) is Value(declared) else {
    fail("expected the saved report's explicit definition")
  }
  assert_eq(declared.resource.uri, periodic)
  assert_eq(
    client.get_metric_report_definition(on_request).definition_type.value(),
    Some("OnRequest"),
  )
  assert_eq(reads, [
    root, service, defs, next, periodic, absent, on_request, periodic, on_request,
  ])
}

///|
async test "definition lookups preserve absent null and unknown configuration" {
  let service = "/redfish/v1/TelemetryService"
  let report = service + "/Archive/current/B"
  let definition = service + "/Policy/definitions/B"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let metadata = parse_resource(service, {})
    .telemetry_service()
    .metric_report_definitions(client)
  assert_true(metadata.items is Null && metadata.failures.is_empty())
  let missing = parse_resource(report, {}).metric_report()
  let unavailable = parse_resource(report, { "MetricReportDefinition": null }).metric_report()
  assert_true(missing.metric_report_definition(client) is Missing)
  assert_true(unavailable.metric_report_definition(client) is Null)
  let vendor = parse_resource(definition, {
    "MetricReportDefinitionType": "FutureMode",
    "Schedule": { "RecurrenceInterval": null },
  }).metric_report_definition()
  guard vendor.schedule is Value(plan) else {
    fail("expected declared schedule property")
  }
  assert_eq(vendor.definition_type.value(), Some("FutureMode"))
  assert_true(
    vendor.enabled is Missing &&
    plan.recurrence_interval is Null &&
    plan.max_occurrences is Missing,
  )
  assert_eq(reads, [])
}

///|
test "metric report definitions do not coerce reported configuration" {
  let definition = "/redfish/v1/TelemetryService/Policy/definitions/B"
  for
    payload in [
      ({ "MetricReportDefinitionEnabled": "false" } : Json),
      { "MetricReportDefinitionType": 0 },
      { "Schedule": { "MaxOccurrences": 0.5 } },
    ] {
    try parse_resource(definition, payload).metric_report_definition() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected a malformed definition to fail")
    }
  }
}
