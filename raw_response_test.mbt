///|
async fn with_raw_response(
  path : String,
  status : Int32,
  body : String,
  expected_header : String,
  read : async (String) -> Unit,
) -> Unit {
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, _body, conn) {
        assert_true(request.meth == Get)
        assert_eq(request.path, path)
        assert_eq(request.headers.get("X-Test").unwrap_or(""), expected_header)
        requests.push(request.path)
        conn.send_response(status, "Synthetic", extra_headers={
          "Content-Type": "application/json",
          "Content-Length": @utf8.encode(body).length().to_string(),
          "Connection": "close",
          "Etag": "\"v1\"",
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
async test "raw response preserves body headers and accepted status" {
  let body = "{\"unparsed\":true}"
  with_raw_response("/redfish/v1/Raw", 200, body, "custom", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.get_response("/redfish/v1/Raw", headers={
      "X-Test": "custom",
    })
    guard result.response is Some(response) else {
      fail("expected raw response")
    }
    assert_eq(response.status, 200)
    assert_eq(response.body, @utf8.encode(body))
    assert_eq(response.headers.get("Etag"), Some("\"v1\""))
    assert_true(result.error is None)
  })
}

///|
async test "raw response accepts 201 202 and 204" {
  for status in [201, 202, 204] {
    with_raw_response("/redfish/v1/Raw", status, "", "", async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.get_response("/redfish/v1/Raw")
      guard result.response is Some(response) else {
        fail("expected raw response")
      }
      assert_eq(response.status, status)
      assert_eq(response.body.length(), 0)
      assert_true(result.error is None)
    })
  }
}

///|
async test "raw response rejects nonstandard success and minimizes error data" {
  with_raw_response("/redfish/v1/Raw", 203, "synthetic-private-body", "", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.get_response("/redfish/v1/Raw")
    assert_true(result.response is None)
    guard result.error is Some(error) else { fail("expected HTTP 203") }
    assert_true(error is @moonredfish.HttpStatus(203))
    assert_false(error.to_string().contains("synthetic-private-body"))
  })
}

///|
async test "raw response preserves 304 response and NotModified" {
  with_raw_response("/redfish/v1/Raw", 304, "", "", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.get_response("/redfish/v1/Raw")
    guard result.response is Some(response) else {
      fail("expected 304 response")
    }
    assert_eq(response.status, 304)
    assert_eq(response.body.length(), 0)
    assert_eq(response.headers.get("Etag"), Some("\"v1\""))
    assert_true(result.error is Some(@moonredfish.NotModified))
  })
}

///|
async test "raw response empty path uses service root" {
  with_raw_response("/redfish/v1/", 200, "{\"Id\":\"RootService\"}", "custom", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.get_response("", headers={ "X-Test": "custom" })
    guard result.response is Some(response) else {
      fail("expected root response")
    }
    assert_eq(response.status, 200)
    assert_eq(response.body, b"{\"Id\":\"RootService\"}")
  })
}

///|
async test "resource GET uses the same status and service root rules" {
  with_raw_response("/redfish/v1/Raw", 203, "{}", "", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    assert_true(
      try {
        ignore(client.get("/redfish/v1/Raw"))
        false
      } catch {
        @moonredfish.HttpStatus(203) => true
        _ => false
      },
    )
  })
  with_raw_response("/redfish/v1/", 200, "{\"Id\":\"RootService\"}", "", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    assert_eq(client.get("").id, Some("RootService"))
  })
}
