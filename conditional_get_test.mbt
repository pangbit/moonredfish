///|
async fn with_conditional_response(
  status : Int32,
  response_etag : String,
  body : String,
  expected_if_none_match : String,
  read : async (String) -> Unit,
) -> Unit {
  let path = "/redfish/v1/ConditionalGetTest"
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, _body, conn) {
        assert_true(request.meth == Get)
        assert_eq(request.path, path)
        assert_eq(
          request.headers.get("If-None-Match").unwrap_or(""),
          expected_if_none_match,
        )
        requests.push(request.path)
        conn.send_response(status, "Synthetic", extra_headers={
          "Content-Type": "application/json",
          "Content-Length": @utf8.encode(body).length().to_string(),
          "Connection": "close",
          "Etag": response_etag,
        })
        conn.write_string(body)
        conn.end_response()
      })
    })
    read("http://127.0.0.1:" + server.addr.port().to_string())
    assert_eq(requests, [path])
    group.return_immediately(())
  })
}

///|
async test "refresh returns the original resource and NotModified on 304" {
  let resource = @moonredfish.parse_resource("/redfish/v1/ConditionalGetTest", {
    "Id": "Old",
    "@odata.etag": "\"v1\"",
  })
  with_conditional_response(304, "\"v2\"", "", "\"v1\"", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = resource.refresh(client)
    assert_eq(result.resource.id, Some("Old"))
    assert_eq(result.resource.get_etag(), "\"v1\"")
    assert_true(result.error is Some(@moonredfish.NotModified))
  })
}

///|
async test "refresh returns an updated resource on success" {
  let resource = @moonredfish.parse_resource("/redfish/v1/ConditionalGetTest", {
    "Id": "Old",
    "@odata.etag": "\"v1\"",
  })
  with_conditional_response(200, "\"v2\"", "{\"Id\":\"New\"}", "\"v1\"", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = resource.refresh(client)
    assert_eq(result.resource.id, Some("New"))
    assert_eq(result.resource.get_etag(), "\"v2\"")
    assert_true(result.error is None)
  })
}

///|
async test "reload uses caller-supplied conditional headers" {
  let resource = @moonredfish.parse_resource("/redfish/v1/ConditionalGetTest", {
    "Id": "Old",
    "@odata.etag": "\"v1\"",
  })
  with_conditional_response(304, "\"v2\"", "", "\"custom\"", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = resource.reload(client, headers={
      "If-None-Match": "\"custom\"",
    })
    assert_eq(result.resource.id, Some("Old"))
    assert_true(result.error is Some(@moonredfish.NotModified))
  })
}

///|
async test "refresh returns HTTP errors and identifies only 412" {
  for (status, expected) in [(412, true), (403, false)] {
    with_conditional_response(status, "", "{}", "\"v1\"", async fn(endpoint) {
      let resource = @moonredfish.parse_resource(
        "/redfish/v1/ConditionalGetTest",
        { "Id": "Old", "@odata.etag": "\"v1\"" },
      )
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = resource.refresh(client)
      assert_eq(result.resource.id, Some("Old"))
      guard result.error is Some(error) else { fail("expected HTTP error") }
      assert_eq(@moonredfish.is_412_precondition_failed(error), expected)
    })
  }
}

///|
async test "refresh without ETag reloads unconditionally and generic GET rejects 304" {
  with_conditional_response(304, "", "", "", async fn(endpoint) {
    let resource = @moonredfish.parse_resource(
      "/redfish/v1/ConditionalGetTest",
      { "Id": "Old" },
    )
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = resource.refresh(client)
    assert_eq(result.resource.id, Some("Old"))
    assert_true(result.error is Some(@moonredfish.NotModified))
  })
  with_conditional_response(304, "", "", "", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    assert_true(
      try {
        ignore(client.get("/redfish/v1/ConditionalGetTest"))
        false
      } catch {
        @moonredfish.NotModified => true
        _ => false
      },
    )
  })
}

///|
async test "refresh rejects an empty resource URI without a request" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  guard client.resolve_or_get(
      @moonredfish.resolve_link({ "Id": "Inline" }),
      @moonredfish.Resource::certificate,
    )
    is Value(certificate) else {
    fail("expected inline resource")
  }
  let result = certificate.resource.refresh(client)
  assert_eq(result.resource.id, Some("Inline"))
  assert_true(result.error is Some(@moonredfish.InvalidResponse(_)))
}
