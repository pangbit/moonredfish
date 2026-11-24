///|
async test "empty typed collection links return nil without requests" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let accounts = client.list_referenced_manager_accounts("")
  assert_true(accounts.items is Null)
  assert_eq(accounts.failures.length(), 0)
  let roles = client.list_referenced_roles("")
  assert_true(roles.items is Null)
  assert_eq(roles.failures.length(), 0)
  let certificates = client.list_referenced_certificates("")
  assert_true(certificates.items is Null)
  assert_eq(certificates.failures.length(), 0)
}

///|
fn assert_inline_certificate(
  result : @moonredfish.TypedCollection[@moonredfish.Certificate],
) -> Unit raise {
  match result.items {
    Value(items) => assert_eq(items.length(), 1)
    _ => fail("expected one inline certificate")
  }
}

///|
async test "typed certificate collection retains inline items on a pagination cycle" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  let body = "{\"Members\":[{\"Id\":\"Inline\"}],\"Members@odata.nextLink\":\"" +
    path +
    "\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.list_referenced_certificates(path)
    assert_inline_certificate(result)
    assert_true(
      match result.failures[path] {
        @moonredfish.PaginationCycle => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection retains inline items on the page limit" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  let body = "{\"Members\":[{\"Id\":\"Inline\"}],\"Members@odata.nextLink\":\"/redfish/v1/OtherPage\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_pages=1,
    )
    let result = client.list_referenced_certificates(path)
    assert_inline_certificate(result)
    assert_true(
      match result.failures[path] {
        @moonredfish.PageLimit => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection reports the member limit before resolution" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  let body = "{\"Members\":[{\"Id\":\"One\"},{\"Id\":\"Two\"}]}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_members=1,
    )
    let result = client.list_referenced_certificates(path)
    assert_true(result.items is Null)
    assert_true(
      match result.failures[path] {
        @moonredfish.MemberLimit => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection reports the total response byte budget" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  let body = "{\"Name\":\"certificate collection response exceeding the configured sixty-four-byte total budget\"}"
  assert_true(@utf8.encode(body).length() > 64)
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_response_bytes=4096,
      max_total_response_bytes=64,
    )
    let result = client.list_referenced_certificates(path)
    assert_true(result.items is Null)
    assert_true(
      match result.failures[path] {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection reports the operation deadline" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  with_account_service_response("{\"Members\":[]}", 300, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      timeout_ms=1500,
      operation_timeout_ms=50,
    )
    let result = client.list_referenced_certificates(path)
    assert_true(result.items is Null)
    assert_true(
      match result.failures[path] {
        @moonredfish.OperationTimeout => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection reports malformed JSON by initial URI" {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  with_account_service_response("not-json", 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.list_referenced_certificates(path)
    assert_true(result.items is Null)
    assert_true(
      match result.failures[path] {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  })
}

///|
async test "typed certificate collection reports an unsafe initial URI without a request" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let path = "/outside"
  let result = client.list_referenced_certificates(path)
  assert_true(result.items is Null)
  assert_true(
    match result.failures[path] {
      @moonredfish.InvalidPath => true
      _ => false
    },
  )
  guard result.collection_error() is Some(error) else {
    fail("expected collection error")
  }
  assert_true(error.to_string().contains("\"link\":\"/outside\""))
  assert_true(error.to_string().contains("\"error\":\"invalid path\""))
}

///|
fn invalid_path_error() -> Error {
  try {
    ignore(@moonredfish.parse_resource("/outside", {}))
    fail("unreachable")
  } catch {
    error => error
  }
}

///|
fn invalid_response_error() -> Error {
  try {
    ignore(
      @moonredfish.parse_resource("/redfish/v1/Certificates/demo", {
        "CertificateString": false,
      }).certificate(),
    )
    fail("unreachable")
  } catch {
    error => error
  }
}

///|
fn failure_error(message : String) -> Error {
  fail(message) catch {
    error => error
  }
}

///|
async test "collection error is empty only without failures" {
  let empty = @moonredfish.CollectionError::new()
  assert_true(empty.is_empty())
  assert_eq(empty.to_string(), "failed to retrieve some items: []")
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  assert_true(
    client.list_referenced_manager_accounts("").collection_error() is None,
  )
}

///|
test "collection error exposes structured bounded failure text" {
  let failures : Map[String, Error] = Map([])
  failures["/redfish/v1/Items/a"] = invalid_path_error()
  failures["/redfish/v1/Items/b"] = invalid_response_error()
  failures["/redfish/v1/Items/b"] = invalid_response_error()
  let error = @moonredfish.CollectionError::new(failures~)
  assert_false(error.is_empty())
  let prefix = "failed to retrieve some items: "
  let text = error.to_string()
  assert_true(text.has_prefix(prefix))
  guard @json.parse(text[prefix.length():].to_owned()) is Array(entries) else {
    fail("expected structured collection error")
  }
  assert_eq(entries.length(), 2)
  let actual : Map[String, String] = Map([])
  for entry in entries {
    guard entry is { "link": String(link), "error": String(message), .. } else {
      fail("expected link and error fields")
    }
    actual[link] = message
  }
  assert_eq(
    actual,
    Map([
      ("/redfish/v1/Items/a", "invalid path"),
      ("/redfish/v1/Items/b", "invalid response"),
    ]),
  )
}

///|
test "collection error text does not echo arbitrary response messages" {
  let secret = "synthetic-password-canary"
  let failures : Map[String, Error] = Map([])
  failures["/redfish/v1/Items/secret"] = failure_error(secret)
  let error = @moonredfish.CollectionError::new(failures~)
  let text = error.to_string()
  assert_false(text.contains(secret))
  assert_true(text.contains("\"error\":\"error\""))
  assert_false(@debug.Repr::Repr(error).to_string().contains(secret))
}
