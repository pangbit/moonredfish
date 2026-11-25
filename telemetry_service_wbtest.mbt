///|
async test "service root telemetry summary does not fetch report collections or actions" {
  let root = "/redfish/v1/"
  let telemetry = root + "TelemetryService"
  let reports = telemetry + "/Archive/current"
  let definitions = telemetry + "/Policy/definitions"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "TelemetryService": link(telemetry) }),
      (
        telemetry,
        {
          "Id": "telemetry",
          "ServiceEnabled": false,
          "MinCollectionInterval": "PT5.25S",
          "MaxReports": 0,
          "Status": {
            "State": "Disabled",
            "Health": "Warning",
            "HealthRollup": "VendorNewState",
          },
          "MetricReports": link(reports),
          "MetricReportDefinitions": link(definitions),
          "MetricDefinitions": link(telemetry + "/ignored-definitions"),
          "Triggers": link(telemetry + "/ignored-triggers"),
          "Actions": {
            "#TelemetryService.ClearMetricReports": {
              "target": "/redfish/v1/Actions/ignored",
            },
          },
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
  guard client.telemetry_service(client.service_root()) is Value(service) &&
    service.status is Value(health) else {
    fail("expected explicitly advertised telemetry metadata")
  }
  assert_eq(service.resource.uri, telemetry)
  assert_eq(service.service_enabled.value(), Some(false))
  assert_eq(service.min_collection_interval.value(), Some("PT5.25S"))
  assert_eq(service.max_reports.value(), Some(0L))
  assert_eq(service.metric_reports_uri.value(), Some(reports))
  assert_eq(service.metric_report_definitions_uri.value(), Some(definitions))
  assert_eq(health.state.value(), Some("Disabled"))
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(health.health_rollup.value(), Some("VendorNewState"))
  assert_eq(reads, [root, telemetry])
  let direct = client.get_telemetry_service(telemetry)
  assert_eq(direct.service_enabled.value(), Some(false))
  assert_eq(reads, [root, telemetry, telemetry])
}

///|
async test "missing and null telemetry service or fields stay distinct from explicit false and zero" {
  let root = "/redfish/v1/"
  let telemetry = root + "TelemetryService"
  let snapshot = Client::from_inventory(
    Map([
      (
        telemetry,
        { "Id": "telemetry", "ServiceEnabled": true, "MaxReports": 12 },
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
  assert_true(client.telemetry_service(parse_resource(root, {})) is Missing)
  assert_true(
    client.telemetry_service(parse_resource(root, { "TelemetryService": null }))
    is Null,
  )
  let expanded = parse_resource(root, {
    "TelemetryService": {
      "@odata.id": Json::string(telemetry),
      "Id": "telemetry",
      "ServiceEnabled": null,
      "MetricReports": null,
    },
  })
  guard client.telemetry_service(expanded) is Value(inline) else {
    fail("expected local expanded telemetry metadata")
  }
  assert_true(
    inline.service_enabled is Null &&
    inline.max_reports is Missing &&
    inline.status is Missing,
  )
  assert_true(
    inline.metric_reports_uri is Null &&
    inline.metric_report_definitions_uri is Missing,
  )
  assert_eq(reads, [])
  guard client.telemetry_service(expanded) is Value(fresh) else {
    fail("expected declared service on explicit refresh")
  }
  assert_eq(fresh.service_enabled.value(), Some(true))
  assert_eq(fresh.max_reports.value(), Some(12L))
  assert_eq(reads, [telemetry])
}

///|
test "telemetry service does not coerce malformed metadata" {
  let path = "/redfish/v1/TelemetryService"
  for
    payload in [
      ({ "ServiceEnabled": "false" } : Json),
      { "MaxReports": 0.5 },
      { "MinCollectionInterval": 5 },
      { "MetricReports": {} },
    ] {
    try parse_resource(path, payload).telemetry_service() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid typed telemetry metadata")
    }
  }
}
