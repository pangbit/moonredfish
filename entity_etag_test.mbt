///|
async fn with_etag_response(
  body : String,
  response_etag : String,
  read : async (String) -> Unit,
) -> Unit {
  let path = "/redfish/v1/EntityEtagTest"
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, _body, conn) {
        assert_true(request.meth == Get)
        assert_eq(request.path, path)
        requests.push(request.path)
        conn.send_response(200, "Synthetic", extra_headers={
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
test "resource ETag controls conditional headers without changing parsed JSON" {
  let raw : Json = { "@odata.etag": "\"v1\"" }
  let resource = @moonredfish.parse_resource("/redfish/v1/Systems/1", raw)
  assert_eq(resource.get_etag(), "\"v1\"")
  assert_eq(resource.json, raw)
  assert_eq(resource.headers().get("If-Match"), Some("\"v1\""))
  resource.strip_etag_quotes(true)
  assert_eq(resource.headers().get("If-Match"), Some("v1"))
  assert_eq(resource.get_etag(), "v1")
  assert_eq(resource.json, raw)
  resource.set_etag("\"v2\"")
  resource.disable_etag_match(true)
  assert_true(resource.is_etag_match_disabled())
  assert_true(resource.headers().is_empty())
  assert_eq(resource.get_etag(), "\"v2\"")
  resource.disable_etag_match(false)
  assert_false(resource.is_etag_match_disabled())
  assert_eq(resource.headers().get("If-Match"), Some("v2"))
  resource.strip_etag_quotes(false)
  assert_eq(resource.headers().get("If-Match"), Some("v2"))
}

///|
async test "resource captures and sanitizes an HTTP ETag when JSON has none" {
  with_etag_response("{\"Id\":\"System\"}", "\"v1-gzip\"", async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let resource = client.get("/redfish/v1/EntityEtagTest")
    assert_eq(resource.get_etag(), "\"v1\"")
    assert_eq(resource.headers().get("If-Match"), Some("\"v1\""))
  })
}

///|
async test "resource JSON ETag takes precedence over the HTTP header" {
  with_etag_response("{\"@odata.etag\":\"\\\"json\\\"\"}", "\"header\"", async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let resource = client.get("/redfish/v1/EntityEtagTest")
    assert_eq(resource.get_etag(), "\"json\"")
    assert_eq(resource.headers().get("If-Match"), Some("\"json\""))
  })
}
