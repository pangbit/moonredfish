///|
test "session metadata preserves reported values and raw sensitive fields" {
  let raw : Json = {
    "UserName": "synthetic-user",
    "SessionType": "Redfish",
    "ClientOriginIPAddress": "192.0.2.1",
    "Context": "synthetic-context",
    "CreatedTime": "2026-01-01T00:00:00Z",
    "ExpirationTime": "2026-01-02T00:00:00Z",
    "@odata.context": "/redfish/v1/$metadata#SessionService/Sessions/$entity",
    "@odata.type": "#Session.v1_8_0.Session",
    "Oem": { "Synthetic": true },
    "OemSessionType": "SyntheticSession",
    "Roles": ["Administrator", "Operator", "Administrator"],
    "Password": null,
    "Token": null,
  }
  let session = @moonredfish.parse_resource(
    "/redfish/v1/SessionService/Sessions/1", raw,
  ).session()
  assert_eq(session.resource.json, raw)
  assert_eq(session.user_name.value(), Some("synthetic-user"))
  assert_eq(
    session.session_type.value(),
    Some(@moonredfish.RedfishSessionTypes),
  )
  assert_eq(session.client_origin_ip_address.value(), Some("192.0.2.1"))
  assert_eq(session.context.value(), Some("synthetic-context"))
  assert_eq(session.created_time.value(), Some("2026-01-01T00:00:00Z"))
  assert_eq(session.expiration_time.value(), Some("2026-01-02T00:00:00Z"))
  assert_true(session.odata_context is Value(_))
  assert_eq(session.odata_type.value(), Some("#Session.v1_8_0.Session"))
  assert_eq(session.oem_session_type.value(), Some("SyntheticSession"))
  assert_eq(
    session.roles.value(),
    Some(["Administrator", "Operator", "Administrator"]),
  )
}

///|
test "session defaults nil lists and selected wrong types follow the model" {
  let empty = @moonredfish.parse_resource(
    "/redfish/v1/SessionService/Sessions/1",
    {},
  ).session()
  assert_eq(empty.user_name.value(), Some(""))
  assert_eq(empty.session_type.value(), Some(""))
  assert_true(empty.roles is Null)
  assert_true(empty.oem is Missing)
  let raw : Json = {
    "UserName": null,
    "SessionType": null,
    "Oem": null,
    "Roles": [null, "Operator", null],
  }
  let session = @moonredfish.parse_resource(
    "/redfish/v1/SessionService/Sessions/1", raw,
  ).session()
  assert_eq(session.user_name.value(), Some(""))
  assert_eq(session.session_type.value(), Some(""))
  assert_eq(session.roles.value(), Some(["", "Operator", ""]))
  assert_true(session.oem is Null)
  for
    raw in (
      [{ "UserName": false }, { "SessionType": 1 }, { "Roles": [false] }] :
      Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource(
            "/redfish/v1/SessionService/Sessions/1", raw,
          ).session(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
test "session type constants retain their exact values" {
  let values = [
    @moonredfish.HostConsoleSessionTypes,
    @moonredfish.ManagerConsoleSessionTypes,
    @moonredfish.IPMISessionTypes,
    @moonredfish.KVMIPSessionTypes,
    @moonredfish.OEMSessionTypes,
    @moonredfish.RedfishSessionTypes,
    @moonredfish.VirtualMediaSessionTypes,
    @moonredfish.WebUISessionTypes,
    @moonredfish.OutboundConnectionSessionTypes,
  ]
  assert_eq(values, [
    "HostConsole", "ManagerConsole", "IPMI", "KVMIP", "OEM", "Redfish", "VirtualMedia",
    "WebUI", "OutboundConnection",
  ])
}

///|
async test "session direct and collection reads preserve inline order and duplicates" {
  let first = "/redfish/v1/SessionService/Sessions/1"
  let second = "/redfish/v1/SessionService/Sessions/2"
  let collection = "/redfish/v1/SessionService/Sessions"
  let routes : Map[String, (Int32, String)] = Map([])
  routes[first] = (
    200, "{\"Id\":\"1\",\"UserName\":\"first\",\"SessionType\":\"Redfish\"}",
  )
  routes[collection] = (
    200,
    "{\"Members\":[{\"@odata.id\":\"" +
    first +
    "\"},{\"Id\":\"2\",\"UserName\":\"inline\"},{\"@odata.id\":\"" +
    first +
    "\"}]}",
  )
  routes[second] = (200, "{\"Id\":\"unused\"}")
  with_query_routes(routes, [collection, first, first], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.list_referenced_sessions(collection)
    guard result.items is Value(items) else { fail("expected sessions") }
    assert_eq(items.length(), 3)
    assert_eq(items.map(item => item.resource.id), [
      Some("1"),
      Some("2"),
      Some("1"),
    ])
    assert_eq(
      items[0].session_type.value(),
      Some(@moonredfish.RedfishSessionTypes),
    )
    assert_eq(items[1].user_name.value(), Some("inline"))
    assert_true(result.failures.is_empty())
  })
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  assert_true(
    try {
      ignore(client.get_session("/outside"))
      false
    } catch {
      @moonredfish.InvalidPath => true
      _ => false
    },
  )
}
