///|
test "session service exposes metadata status timeouts and defaults" {
  let raw = @json.parse(
    (
      #|{"@odata.context":"/redfish/v1/$metadata#SessionService.SessionService","@odata.type":"#SessionService.v1_2_0.SessionService","Oem":{"Synthetic":true},"AbsoluteSessionTimeout":18446744073709551615,"AbsoluteSessionTimeoutEnabled":true,"ServiceEnabled":true,"SessionTimeout":600,"Status":{"State":"Enabled","Health":"OK","HealthRollup":"Warning"}}
    ),
    preserve_number_repr=true,
  )
  let service = @moonredfish.parse_resource("/redfish/v1/SessionService", raw).session_service()
  assert_eq(service.resource.json, raw)
  assert_eq(
    service.absolute_session_timeout.value(),
    Some(18446744073709551615UL),
  )
  assert_eq(service.absolute_session_timeout_enabled.value(), Some(true))
  assert_eq(service.service_enabled.value(), Some(true))
  assert_eq(service.session_timeout.value(), Some(600UL))
  assert_eq(
    service.odata_context.value(),
    Some("/redfish/v1/$metadata#SessionService.SessionService"),
  )
  assert_eq(
    service.odata_type.value(),
    Some("#SessionService.v1_2_0.SessionService"),
  )
  assert_eq(service.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    service.status.value().map(status => status.state.value()),
    Some(Some("Enabled")),
  )
  assert_eq(
    service.status.value().map(status => status.health.value()),
    Some(Some("OK")),
  )
  assert_eq(
    service.status.value().map(status => status.health_rollup.value()),
    Some(Some("Warning")),
  )
  for
    raw in (
      [{}, { "Status": null, "ServiceEnabled": null, "SessionTimeout": null }] :
      Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/SessionService", raw).session_service()
    assert_eq(service.absolute_session_timeout.value(), Some(0UL))
    assert_eq(service.absolute_session_timeout_enabled.value(), Some(false))
    assert_eq(service.service_enabled.value(), Some(false))
    assert_eq(service.session_timeout.value(), Some(0UL))
    assert_eq(
      service.status.value().map(status => status.state.value()),
      Some(Some("")),
    )
    assert_true(service.oem is Missing)
  }
}

///|
async test "session service rejects invalid values and empty links do no reads" {
  for literal in ["-1", "18446744073709551616", "1.5", "1e3", "\"600\""] {
    let raw = @json.parse(
      "{\"SessionTimeout\":" + literal + "}",
      preserve_number_repr=true,
    )
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/SessionService", raw).session_service(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  for
    raw in (
      [
        { "AbsoluteSessionTimeoutEnabled": 1 },
        { "ServiceEnabled": "true" },
        { "Status": { "Health": false } },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/SessionService", raw).session_service(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        { "Sessions": null },
        { "Sessions": { "@odata.id": "", "href": "" } },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/SessionService", raw).session_service()
    let result = service.sessions(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
async test "session service direct collection raw bytes and limits" {
  let body = "{\"Id\":\"SessionService\",\"SessionTimeout\":600,\"ServiceEnabled\":true}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let service = client.get_session_service(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    assert_eq(service.session_timeout.value(), Some(600UL))
    assert_eq(service.service_enabled.value(), Some(true))
    assert_eq(service.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"SessionTimeout\":60}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_session_services(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline service")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].session_timeout.value(), Some(60UL))
      assert_true(result.failures.is_empty())
    },
  )
  let oversized = "{\"Oem\":{\"synthetic\":\"this session service response exceeds the selected total byte budget\"}}"
  with_account_service_response(oversized, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(
          client.get_session_service("/redfish/v1/AccountServiceBudgetTest"),
        )
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}
