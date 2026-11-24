///|
test "API filter applies skip and top in order and can reset" {
  let filter = @moonredfish.APIFilter::new()
  assert_eq(filter.to_string(), "")
  filter.set_filter([
    @moonredfish.with_skip(3),
    @moonredfish.with_top(2),
    @moonredfish.with_skip(-1),
  ])
  assert_eq(filter.to_string(), "?$skip=3&$top=2&$skip=-1")
  filter.set_filter([])
  assert_eq(filter.to_string(), "?")
  filter.clear_filter()
  assert_eq(filter.to_string(), "")
}

///|
test "query builder separates resource collection and defaults" {
  let client = @moonredfish.Client::new("https://bmc.example.invalid", default_query_options=[
    @moonredfish.with_collection_query_opts([
      @moonredfish.with_expand("*"),
      @moonredfish.with_expand_level(1),
    ]),
    @moonredfish.with_resource_query_opts([@moonredfish.with_expand("~")]),
  ])
  assert_eq(client.get_settings().default_query_options.length(), 2)
  assert_eq(
    client.build_query("/redfish/v1/Systems", true, [
      @moonredfish.with_collection_query_opts([
        @moonredfish.with_expand_level(3),
      ]),
      @moonredfish.with_resource_query_opts([
        @moonredfish.with_expand(@moonredfish.ExpandNone),
      ]),
    ]),
    "/redfish/v1/Systems?$expand=*($levels=3)",
  )
  assert_eq(
    client.build_query("/redfish/v1/Systems/1", false, [
      @moonredfish.with_resource_query_opts([
        @moonredfish.with_expand(@moonredfish.ExpandNone),
      ]),
    ]),
    "/redfish/v1/Systems/1",
  )
  assert_eq(
    client.build_query("/redfish/v1/Systems?$skip=1", true, [
      @moonredfish.with_collection_query_opts([
        @moonredfish.with_expand(@moonredfish.ExpandOptionPeriod),
        @moonredfish.with_expand_level(-1),
      ]),
    ]),
    "/redfish/v1/Systems?$skip=1?$expand=.",
  )
}

///|
async fn with_query_routes(
  routes : Map[String, (Int32, String)],
  expected : Array[String],
  read : async (String) -> Unit,
) -> Unit {
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[String] = []
  let unexpected : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, _body, conn) {
        requests.push(request.path)
        if !routes.contains(request.path) {
          unexpected.push(request.path)
        }
        let (status, body) = routes.get(request.path).unwrap_or((405, "{}"))
        conn.send_response(status, "Synthetic", extra_headers={
          "Content-Type": "application/json",
          "Content-Length": @utf8.encode(body).length().to_string(),
          "Connection": "close",
        })
        conn.write_string(body)
        conn.end_response()
      })
    })
    read("http://127.0.0.1:" + server.addr.port().to_string())
    assert_eq(requests, expected)
    assert_eq(unexpected, [])
    group.return_immediately(())
  })
}

///|
async test "collection expansion uses inline first page and plain continuation" {
  let expanded = "/redfish/v1/QueryCollection?$expand=*($levels=2)"
  let continuation = "/redfish/v1/QueryCollection?page=2"
  let member_uri = "/redfish/v1/QueryMember"
  let routes : Map[String, (Int32, String)] = Map([])
  routes[expanded] = (
    200,
    "{\"Members\":[{\"Id\":\"Inline\",\"CertificateString\":\"expanded\"}],\"Members@odata.nextLink\":\"" +
    continuation +
    "\"}",
  )
  routes[continuation] = (
    200,
    "{\"Members\":[{\"@odata.id\":\"" + member_uri + "\"}]}",
  )
  routes[member_uri] = (
    200, "{\"Id\":\"Fetched\",\"CertificateString\":\"fetched\"}",
  )
  with_query_routes(routes, [expanded, continuation, member_uri], async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.get_collection_objects(
      "/redfish/v1/QueryCollection",
      @moonredfish.Resource::certificate,
      query=[
        @moonredfish.with_collection_query_opts([
          @moonredfish.with_expand("*"),
          @moonredfish.with_expand_level(2),
        ]),
      ],
    )
    guard result.items is Value(items) else { fail("expected expanded items") }
    assert_eq(items.length(), 2)
    assert_eq(items[0].certificate_string.value(), Some("expanded"))
    assert_eq(items[1].certificate_string.value(), Some("fetched"))
    assert_true(result.failures.is_empty())
  })
}

///|
async test "collection expand fallback retries without expand" {
  let expanded = "/redfish/v1/FallbackCollection?$expand=~"
  let plain = "/redfish/v1/FallbackCollection"
  let routes : Map[String, (Int32, String)] = Map([])
  routes[expanded] = (403, "{}")
  routes[plain] = (200, "{\"Members\":[{\"Id\":\"Fallback\"}]}")
  with_query_routes(routes, [expanded, plain], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true, default_query_options=[
      @moonredfish.with_collection_query_opts([
        @moonredfish.with_expand("~"),
        @moonredfish.with_expand_fallback(true),
      ]),
    ])
    let result = client.get_collection_objects(
      plain,
      @moonredfish.Resource::certificate,
    )
    guard result.items is Value(items) else { fail("expected fallback item") }
    assert_eq(items.length(), 1)
    assert_true(result.failures.is_empty())
  })
}

///|
async test "collection does not retry when expand fallback is disabled" {
  let expanded = "/redfish/v1/FallbackCollection?$expand=~"
  let plain = "/redfish/v1/FallbackCollection"
  let routes : Map[String, (Int32, String)] = Map([])
  routes[expanded] = (403, "{}")
  routes[plain] = (200, "{\"Members\":[{\"Id\":\"MustNotRead\"}]}")
  with_query_routes(routes, [expanded], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true, default_query_options=[
      @moonredfish.with_collection_query_opts([
        @moonredfish.with_expand("~"),
        @moonredfish.with_expand_fallback(false),
      ]),
    ])
    let result = client.get_collection_objects(
      plain,
      @moonredfish.Resource::certificate,
    )
    assert_true(result.items is Null)
    assert_true(
      match result.failures[plain] {
        @moonredfish.HttpStatus(403) => true
        _ => false
      },
    )
  })
}
