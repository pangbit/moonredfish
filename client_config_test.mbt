///|
async fn with_connect_routes(
  routes : Map[String, (Int32, String)],
  expected : Array[(String, String)],
  read : async (String) -> Unit,
) -> Unit {
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[(String, String)] = []
  let unexpected : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, body, conn) {
        let meth = match request.meth {
          Get => "GET"
          Post => "POST"
          _ => "OTHER"
        }
        requests.push((meth, request.path))
        if request.path == "/redfish/v1/Systems" {
          assert_eq(
            request.headers.get("X-Auth-Token"),
            Some("synthetic-token"),
          )
        }
        if !routes.contains(request.path) {
          unexpected.push(request.path)
        }
        let (status, response_body) = routes
          .get(request.path)
          .unwrap_or((405, "{}"))
        if request.meth == Post {
          let data = @buffer.Buffer()
          while body.read_some(max_len=8192) is Some(chunk) {
            data.write_bytesview(chunk)
          }
          let credentials = @json.parse(@utf8.decode(data.to_bytes()))
          guard credentials
            is {
              "UserName": String("synthetic-user"),
              "Password": String("synthetic-password"),
              ..
            } else {
            fail("unexpected session credentials")
          }
        }
        conn.send_response(status, "Synthetic", extra_headers={
          "Content-Type": "application/json",
          "Content-Length": @utf8.encode(response_body).length().to_string(),
          "Connection": "close",
          "X-Auth-Token": "synthetic-token",
          "Location": "/redfish/v1/Sessions/1",
        })
        conn.write_string(response_body)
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
async test "connect reads root once before session creation" {
  let root = "{\"Id\":\"RootService\",\"Links\":{\"Sessions\":{\"@odata.id\":\"/redfish/v1/Sessions\"}}}"
  let routes : Map[String, (Int32, String)] = Map([])
  routes["/redfish/v1/"] = (200, root)
  routes["/redfish/v1/Sessions"] = (201, "{}")
  routes["/redfish/v1/Systems"] = (200, "{\"Id\":\"System\"}")
  with_connect_routes(
    routes,
    [
      ("GET", "/redfish/v1/"),
      ("POST", "/redfish/v1/Sessions"),
      ("GET", "/redfish/v1/Systems"),
    ],
    async fn(endpoint) {
      let client = @moonredfish.connect(
        @moonredfish.ClientConfig::new(
          endpoint,
          username="synthetic-user",
          password="synthetic-password",
          allow_loopback_http=true,
        ),
      )
      assert_eq(client.get_service().unwrap().id, Some("RootService"))
      assert_eq(client.get("/redfish/v1/Systems").id, Some("System"))
    },
  )
}

///|
async test "connect configures auto expand from service capabilities" {
  let root = "{\"Id\":\"RootService\",\"ProtocolFeaturesSupported\":{\"ExpandQuery\":{\"NoLinks\":false,\"Links\":true,\"ExpandAll\":false,\"Levels\":true,\"MaxLevels\":2}}}"
  let routes : Map[String, (Int32, String)] = Map([])
  routes["/redfish/v1/"] = (200, root)
  with_connect_routes(routes, [("GET", "/redfish/v1/")], async fn(endpoint) {
    let client = @moonredfish.connect_context(
      @moonredfish.ClientConfig::new(
        endpoint,
        auto_expand=true,
        auto_expand_levels=5UL,
        allow_loopback_http=true,
      ),
    )
    assert_eq(client.get_settings().default_query_options.length(), 1)
    assert_eq(
      client.build_query("/redfish/v1/Systems", true, []),
      "/redfish/v1/Systems?$expand=~($levels=2)",
    )
  })
  let no_links = "{\"Id\":\"RootService\",\"ProtocolFeaturesSupported\":{\"ExpandQuery\":{\"NoLinks\":true,\"Links\":true,\"ExpandAll\":true,\"Levels\":true,\"MaxLevels\":1}}}"
  let routes : Map[String, (Int32, String)] = Map([])
  routes["/redfish/v1/"] = (200, no_links)
  with_connect_routes(
    routes,
    [("GET", "/redfish/v1/"), ("GET", "/redfish/v1/")],
    async fn(endpoint) {
      let client = @moonredfish.connect_default_context(
        endpoint,
        allow_loopback_http=true,
      )
      assert_eq(client.get_service().unwrap().id, Some("RootService"))
      let expanded = @moonredfish.connect(
        @moonredfish.ClientConfig::new(
          endpoint,
          auto_expand=true,
          auto_expand_levels=4UL,
          allow_loopback_http=true,
        ),
      )
      assert_eq(
        expanded.build_query("/redfish/v1/Systems", true, []),
        "/redfish/v1/Systems?$expand=.($levels=1)",
      )
    },
  )
}

///|
async test "connect imports a validated existing session" {
  let root = "{\"Id\":\"RootService\",\"Links\":{\"Sessions\":{\"@odata.id\":\"/redfish/v1/Sessions\"}}}"
  let routes : Map[String, (Int32, String)] = Map([])
  routes["/redfish/v1/"] = (200, root)
  routes["/redfish/v1/Systems"] = (200, "{\"Id\":\"System\"}")
  let session = @moonredfish.ClientSession::new(
    "/redfish/v1/Sessions/1", "synthetic-token",
  )
  assert_eq(session.id(), "/redfish/v1/Sessions/1")
  assert_eq(session.token(), "synthetic-token")
  with_connect_routes(
    routes,
    [("GET", "/redfish/v1/"), ("GET", "/redfish/v1/Systems")],
    async fn(endpoint) {
      let client = @moonredfish.connect(
        @moonredfish.ClientConfig::new(
          endpoint,
          session~,
          allow_loopback_http=true,
        ),
      )
      assert_eq(client.get("/redfish/v1/Systems").id, Some("System"))
    },
  )
  let invalid = @moonredfish.ClientSession::new(
    "/redfish/v1/Other/1", "synthetic-token",
  )
  with_connect_routes(routes, [("GET", "/redfish/v1/")], async fn(endpoint) {
    assert_true(
      try {
        ignore(
          @moonredfish.connect(
            @moonredfish.ClientConfig::new(
              endpoint,
              session=invalid,
              allow_loopback_http=true,
            ),
          ),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  })
}

///|
async test "connect rejects basic auth before any request" {
  let rejected = try {
    ignore(
      @moonredfish.connect(
        @moonredfish.ClientConfig::new(
          "http://127.0.0.1:1",
          basic_auth=true,
          username="synthetic-user",
          password="synthetic-password",
        ),
      ),
    )
    false
  } catch {
    @moonredfish.InvalidOptions => true
    _ => false
  }
  assert_true(rejected)
  let lazy_client = @moonredfish.Client::new("https://bmc.example.invalid")
  assert_true(lazy_client.get_service() is None)
}
