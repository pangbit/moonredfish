///|
test "account service reports independent authentication capabilities and restrictions" {
  let raw : Json = {
    "HTTPBasicAuth": "Enabled",
    "LocalAccountAuth": "Fallback",
    "ServiceEnabled": false,
    "RequireChangePasswordAction": true,
    "PasswordGuidanceMessage": "Synthetic guidance 说明",
    "PasswordGuidanceMessageId": "Synthetic.1.0.Guidance",
    "RestrictedOemPrivileges": ["Synthetic", "Synthetic"],
    "RestrictedPrivileges": ["Login", "FuturePrivilege", "Login"],
    "SupportedAccountTypes": ["Redfish", "FutureType"],
    "SupportedOEMAccountTypes": [],
    "Status": {
      "State": "Disabled",
      "Health": "OK",
      "HealthRollup": "Warning",
      "Oem": {},
    },
    "Oem": { "Synthetic": true },
  }
  let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
  assert_eq(service.resource.json, raw)
  assert_eq(service.http_basic_auth.value(), Some("Enabled"))
  assert_eq(service.local_account_auth.value(), Some("Fallback"))
  assert_eq(service.service_enabled.value(), Some(false))
  assert_eq(service.require_change_password_action.value(), Some(true))
  assert_eq(
    service.password_guidance_message.value(),
    Some("Synthetic guidance 说明"),
  )
  assert_eq(
    service.password_guidance_message_id.value(),
    Some("Synthetic.1.0.Guidance"),
  )
  assert_eq(
    service.restricted_oem_privileges.value(),
    Some(["Synthetic", "Synthetic"]),
  )
  assert_eq(
    service.restricted_privileges.value(),
    Some(["Login", "FuturePrivilege", "Login"]),
  )
  assert_eq(
    service.supported_account_types.value(),
    Some(["Redfish", "FutureType"]),
  )
  assert_eq(service.supported_oem_account_types.value(), Some([]))
  assert_eq(service.status.state.value(), Some("Disabled"))
  assert_eq(service.status.health.value(), Some("OK"))
  assert_eq(service.status.health_rollup.value(), Some("Warning"))
  assert_true(service.status.json is { "Oem": _, .. })
}

///|
test "account service defaults and nil empty null-member lists follow Go" {
  for
    raw in (
      [
        {},
        {
          "HTTPBasicAuth": null,
          "LocalAccountAuth": null,
          "ServiceEnabled": null,
          "RequireChangePasswordAction": null,
          "PasswordGuidanceMessage": null,
          "PasswordGuidanceMessageId": null,
          "RestrictedOemPrivileges": null,
          "RestrictedPrivileges": null,
          "SupportedAccountTypes": null,
          "SupportedOEMAccountTypes": null,
          "Status": null,
        },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    assert_eq(service.resource.json, raw)
    assert_eq(service.http_basic_auth.value(), Some(""))
    assert_eq(service.local_account_auth.value(), Some(""))
    assert_eq(service.service_enabled.value(), Some(false))
    assert_eq(service.require_change_password_action.value(), Some(false))
    assert_eq(service.password_guidance_message.value(), Some(""))
    assert_eq(service.password_guidance_message_id.value(), Some(""))
    assert_true(service.restricted_oem_privileges is Null)
    assert_true(service.restricted_privileges is Null)
    assert_true(service.supported_account_types is Null)
    assert_true(service.supported_oem_account_types is Null)
    assert_eq(service.status.state.value(), Some(""))
    assert_eq(service.status.health.value(), Some(""))
    assert_eq(service.status.health_rollup.value(), Some(""))
  }
  let service = @moonredfish.parse_resource("/redfish/v1/AccountService", {
    "RestrictedPrivileges": [],
    "RestrictedOemPrivileges": [null, "Synthetic", null],
    "SupportedAccountTypes": [null, "FutureType"],
    "SupportedOEMAccountTypes": [],
  }).account_service()
  assert_eq(service.restricted_privileges.value(), Some([]))
  assert_eq(
    service.restricted_oem_privileges.value(),
    Some(["", "Synthetic", ""]),
  )
  assert_eq(service.supported_account_types.value(), Some(["", "FutureType"]))
  assert_eq(service.supported_oem_account_types.value(), Some([]))
}

///|
test "account service rejects malformed selected field types" {
  for
    raw in (
      [
        { "HTTPBasicAuth": false },
        { "ServiceEnabled": "false" },
        { "SupportedAccountTypes": [true] },
        { "Status": [] },
        { "Status": { "Health": 1 } },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service(),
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
async fn with_account_service_response(
  body : String,
  delay_ms : Int32,
  read : async (String) -> Unit,
) -> Unit {
  let path = "/redfish/v1/AccountServiceBudgetTest"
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
    read("http://127.0.0.1:" + server.addr.port().to_string())
    assert_eq(requests, [path])
    group.return_immediately(())
  })
}

///|
async test "typed account service GET enforces total response bytes" {
  let body = "{\"PasswordGuidanceMessage\":\"synthetic guidance longer than the sixty-four-byte total response budget\"}"
  assert_true(@utf8.encode(body).length() > 64)
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_response_bytes=4096,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(
          client.get_account_service("/redfish/v1/AccountServiceBudgetTest"),
        )
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}

///|
async test "typed account service GET enforces the operation deadline" {
  with_account_service_response("{}", 300, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      timeout_ms=1500,
      operation_timeout_ms=50,
    )
    assert_true(
      try {
        ignore(
          client.get_account_service("/redfish/v1/AccountServiceBudgetTest"),
        )
        false
      } catch {
        @moonredfish.OperationTimeout => true
        _ => false
      },
    )
  })
}
