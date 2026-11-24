///|
async test "unadvertised account and role collections return nil without requests" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        { "Accounts": null, "Roles": null },
        { "Accounts": { "@odata.id": "" }, "Roles": { "href": "" } },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw)
    let accounts = client.accounts(service)
    let roles = client.roles(service)
    assert_true(accounts.items is Null)
    assert_true(roles.items is Null)
    assert_true(accounts.failures.is_empty())
    assert_true(roles.failures.is_empty())
    assert_eq(service.json, raw)
  }
}

///|
async test "account Role absent null and empty Links return nil without requests" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        { "RoleId": "MustNotInfer" },
        { "Links": null },
        { "Links": {} },
        { "Links": { "Role": null } },
        { "Links": { "Role": { "@odata.id": "", "href": "" } } },
        { "Links": { "Role": { "Id": "InlineWithoutURI" } } },
      ] : Array[Json]) {
    let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw)
    assert_true(client.account_role(account) is Null)
    assert_eq(account.json, raw)
  }
}

///|
async fn with_role_response(
  body : String,
  delay_ms : Int32,
  read : async (String, @moonredfish.Resource) -> Unit,
) -> Unit {
  let path = "/redfish/v1/RoleBudgetTest"
  let server = @http.Server(@socket.Addr::new(0x7f000001, 0))
  defer server.close()
  let requests : Array[String] = []
  @async.with_task_group(async fn(group) {
    group.spawn_bg(async fn() {
      server.run_forever(async fn(request, _body, conn) {
        assert_true(request.meth == Get)
        assert_eq(request.path, path)
        requests.push(request.path)
        if delay_ms > 0 {
          @async.sleep(delay_ms)
        }
        conn.send_response(200, "Synthetic", extra_headers={
          "Content-Type": "application/json",
          "Content-Length": @utf8.encode(body).length().to_string(),
          "Connection": "close",
        })
        conn.write_string(body)
        conn.end_response()
      })
    })
    let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", {
      "Links": { "Role": { "@odata.id": @json.to_json(path) } },
    })
    read("http://127.0.0.1:" + server.addr.port().to_string(), account)
    assert_eq(requests, [path])
    group.return_immediately(())
  })
}

///|
async test "account Role enforces the total response byte budget" {
  let body = "{\"Id\":\"Role\",\"Name\":\"synthetic long role name exceeding the configured sixty-four-byte operation budget\"}"
  assert_eq(@utf8.encode(body).length(), 105)
  with_role_response(body, 0, async fn(endpoint, account) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_response_bytes=4096,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(client.account_role(account))
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}

///|
async test "account Role enforces the operation deadline" {
  with_role_response("{\"Id\":\"Role\"}", 300, async fn(endpoint, account) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      timeout_ms=1500,
      operation_timeout_ms=50,
    )
    assert_true(
      try {
        ignore(client.account_role(account))
        false
      } catch {
        @moonredfish.OperationTimeout => true
        _ => false
      },
    )
  })
}
