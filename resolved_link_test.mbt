///|
async test "resolved link selects URI and empty shapes without requests" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for raw in ([null, true, 1, [], {}] : Array[Json]) {
    let link = @moonredfish.resolve_link(raw)
    assert_eq(link.uri(), "")
    assert_true(client.resolve_or_get(link, resource => resource) is Null)
  }
  assert_eq(
    @moonredfish.resolve_link({ "@odata.id": "", "href": "/redfish/v1/Target" }).uri(),
    "",
  )
  assert_eq(
    @moonredfish.resolve_link({ "@odata.id": 1, "href": "/redfish/v1/Target" }).uri(),
    "/redfish/v1/Target",
  )
  assert_eq(
    @moonredfish.resolve_link({
      "@odata.id": "/redfish/v1/First",
      "href": "/redfish/v1/Second",
    }).uri(),
    "/redfish/v1/First",
  )
}

///|
async test "resolved link copies share inline consumption and fresh links are independent" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let raw : Json = { "Id": "Inline", "Name": "Synthetic" }
  let link = @moonredfish.resolve_link(raw)
  let copy = link
  guard client.resolve_or_get(link, resource => resource) is Value(first) else {
    fail("expected inline resource")
  }
  assert_eq(first.id, Some("Inline"))
  assert_eq(first.uri, "")
  assert_true(client.resolve_or_get(copy, resource => resource) is Null)
  assert_true(client.resolve_or_get(link, resource => resource) is Null)
  let fresh = @moonredfish.resolve_link(raw)
  assert_true(client.resolve_or_get(fresh, resource => resource) is Value(_))
}

///|
async test "resolved link inline error is consumed before returning failure" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let link = @moonredfish.resolve_link({
    "Id": "InlineError",
    "@Message.ExtendedInfo": [{ "MessageId": "Synthetic.1.Error" }],
  })
  assert_true(
    try {
      ignore(client.resolve_or_get(link, resource => resource))
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(client.resolve_or_get(link, resource => resource) is Null)
}

///|
async test "resolved link fetches and decodes a decorated URI" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  with_account_service_response(
    "{\"Id\":\"Certificate\",\"CertificateString\":\"synthetic\"}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let link = @moonredfish.resolve_link({
        "@odata.id": @json.to_json(path),
        "@odata.type": "#Synthetic.v1_0_0.DecoratedLink",
      })
      guard client.resolve_or_get(link, @moonredfish.Resource::certificate)
        is Value(certificate) else {
        fail("expected certificate")
      }
      assert_eq(certificate.certificate_string.value(), Some("synthetic"))
    },
  )
}
