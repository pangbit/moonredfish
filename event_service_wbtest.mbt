///|
async test "event service inventory keeps declared formats and supports no outbound event operations" {
  let root = "/redfish/v1/"
  let event = root + "EventService"
  let stream = event + "/Events"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "EventService": link(event) }),
      (
        event,
        {
          "Id": "event",
          "ServiceEnabled": false,
          "DeliveryRetryAttempts": 0,
          "DeliveryRetryIntervalSeconds": 15,
          "EventFormatTypes": ["Event", null, "MetricReport", "VendorFormat"],
          "RegistryPrefixes": ["Base", "", null, "DemoOps"],
          "ResourceTypes": ["#Sensor.v1_0_0.Sensor", "Chassis"],
          "ServerSentEventUri": Json::string(stream),
          "Status": { "State": "Disabled", "Health": "Warning" },
          "Subscriptions": link(event + "/Subscriptions"),
          "Actions": {
            "#EventService.SubmitTestEvent": {
              "target": "/redfish/v1/EventService/Actions/ignored",
            },
          },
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
  guard client.event_service(client.service_root()) is Value(service) &&
    service.status is Value(health) else {
    fail("expected the advertised event service only")
  }
  assert_eq(service.resource.uri, event)
  assert_eq(service.service_enabled.value(), Some(false))
  assert_eq(service.delivery_retry_attempts.value(), Some(0L))
  assert_eq(service.delivery_retry_interval_seconds.value(), Some(15L))
  assert_true(
    service.event_format_types
    is Value(
      [Value("Event"), Null, Value("MetricReport"), Value("VendorFormat")]
    ),
  )
  assert_true(
    service.registry_prefixes
    is Value([Value("Base"), Value(""), Null, Value("DemoOps")]),
  )
  assert_true(
    service.resource_types
    is Value([Value("#Sensor.v1_0_0.Sensor"), Value("Chassis")]),
  )
  assert_eq(service.server_sent_event_uri.value(), Some(stream))
  assert_eq(health.state.value(), Some("Disabled"))
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(reads, [root, event])
  assert_eq(client.get_event_service(event).resource.uri, event)
  assert_eq(reads, [root, event, event])
}

///|
async test "event capability absence and inline summary remain independent" {
  let root = "/redfish/v1/"
  let event = root + "EventService"
  let snapshot = Client::from_inventory(
    Map([(event, { "Id": "event", "ServiceEnabled": true })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(client.event_service(parse_resource(root, {})) is Missing)
  assert_true(
    client.event_service(parse_resource(root, { "EventService": null })) is Null,
  )
  let expanded = parse_resource(root, {
    "EventService": {
      "@odata.id": Json::string(event),
      "Id": "event",
      "ServiceEnabled": null,
      "RegistryPrefixes": [],
      "ServerSentEventUri": null,
    },
  })
  guard client.event_service(expanded) is Value(inline) else {
    fail("expected the local summary")
  }
  assert_true(
    inline.service_enabled is Null && inline.event_format_types is Missing,
  )
  assert_true(
    inline.registry_prefixes is Value([]) &&
    inline.server_sent_event_uri is Null,
  )
  assert_eq(reads, [])
  guard client.event_service(expanded) is Value(fresh) else {
    fail("expected an explicit refresh at the advertised URI")
  }
  assert_eq(fresh.service_enabled.value(), Some(true))
  assert_eq(reads, [event])
}

///|
test "event capability parser does not coerce configured counts or endpoint shapes" {
  let path = "/redfish/v1/EventService"
  for
    raw in [
      ({ "DeliveryRetryIntervalSeconds": 1.25 } : Json),
      { "EventFormatTypes": [42] },
      {
        "ServerSentEventUri": { "@odata.id": "/redfish/v1/EventService/Events" },
      },
    ] {
    try parse_resource(path, raw).event_service() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected a reported event capability type error")
    }
  }
}
