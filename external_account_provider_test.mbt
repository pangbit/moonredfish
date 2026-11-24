///|
test "external provider core fields and four embedded account providers retain raw data" {
  let raw : Json = {
    "@odata.id": "/redfish/v1/Providers/Synthetic",
    "Id": "Synthetic",
    "AccountProviderType": "FutureProvider",
    "Priority": 0,
    "Retries": -1,
    "ServiceAddresses": [
      "ldaps://directory.invalid", "ldaps://directory.invalid",
    ],
    "ServiceEnabled": true,
    "TimeoutSeconds": 30,
    "Authentication": {
      "Password": null,
      "Token": null,
      "KerberosKeytab": null,
      "EncryptionKey": null,
    },
  }
  let p = @moonredfish.parse_resource("/redfish/v1/Providers/Synthetic", raw).external_account_provider()
  assert_eq(p.resource.json, raw)
  assert_eq(p.account_provider_type.value(), Some("FutureProvider"))
  assert_eq(p.priority.value(), Some(0UL))
  assert_eq(p.retries.value(), Some(-1L))
  assert_eq(
    p.service_addresses.value(),
    Some(["ldaps://directory.invalid", "ldaps://directory.invalid"]),
  )
  assert_eq(p.service_enabled.value(), Some(true))
  assert_eq(p.timeout_seconds.value(), Some(30L))
  let s = @moonredfish.parse_resource("/redfish/v1/AccountService", {
    "ActiveDirectory": raw,
    "LDAP": raw,
    "OAuth2": raw,
    "TACACSplus": raw,
  }).account_service()
  for embedded in [s.active_directory, s.ldap, s.oauth2, s.tacacsplus] {
    assert_eq(embedded.resource.json, raw)
    assert_eq(embedded.resource.uri, "/redfish/v1/Providers/Synthetic")
    assert_eq(embedded.service_enabled.value(), Some(true))
  }
}

///|
test "external provider missing null empty and null address members follow Go defaults" {
  for
    raw in (
      [
        {},
        {
          "ActiveDirectory": null,
          "LDAP": null,
          "OAuth2": null,
          "TACACSplus": null,
        },
      ] : Array[Json]) {
    let s = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    for p in [s.active_directory, s.ldap, s.oauth2, s.tacacsplus] {
      assert_eq(p.resource.uri, "")
      assert_eq(p.account_provider_type.value(), Some(""))
      assert_eq(p.service_enabled.value(), Some(false))
      assert_true(
        p.priority is Null &&
        p.retries is Null &&
        p.timeout_seconds is Null &&
        p.service_addresses is Null,
      )
    }
  }
  let p = @moonredfish.parse_resource("/redfish/v1/Providers/Null", {
    "AccountProviderType": null,
    "Priority": null,
    "Retries": null,
    "TimeoutSeconds": null,
    "ServiceEnabled": null,
    "ServiceAddresses": [null, "", null],
  }).external_account_provider()
  assert_eq(p.account_provider_type.value(), Some(""))
  assert_true(
    p.priority is Null && p.retries is Null && p.timeout_seconds is Null,
  )
  assert_eq(p.service_enabled.value(), Some(false))
  assert_eq(p.service_addresses.value(), Some(["", "", ""]))
  assert_eq(
    @moonredfish.parse_resource("/redfish/v1/Providers/Empty", {
      "ServiceAddresses": [],
    }).external_account_provider().service_addresses.value(),
    Some([]),
  )
}

///|
test "external provider uses existing exact integer decoders and rejects selected wrong types" {
  let raw = @json.parse(
    "{\"Priority\":18446744073709551615,\"Retries\":-9223372036854775808,\"TimeoutSeconds\":9223372036854775807}",
    preserve_number_repr=true,
  )
  let p = @moonredfish.parse_resource("/redfish/v1/Providers/Integer", raw).external_account_provider()
  assert_eq(p.priority.value().unwrap().to_string(), "18446744073709551615")
  assert_eq(p.retries.value().unwrap().to_string(), "-9223372036854775808")
  assert_eq(
    p.timeout_seconds.value().unwrap().to_string(),
    "9223372036854775807",
  )
  for
    text in [
      "{\"Priority\":-1}", "{\"Retries\":1.0}", "{\"TimeoutSeconds\":9223372036854775808}",
      "{\"ServiceEnabled\":1}", "{\"ServiceAddresses\":[false]}",
    ] {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource(
            "/redfish/v1/Providers/Bad",
            @json.parse(text, preserve_number_repr=true),
          ).external_account_provider(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  assert_true(
    try {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/AccountService", { "LDAP": [] }).account_service(),
      )
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
}

///|
async test "typed external provider GET enforces total response bytes" {
  let body = "{\"ServiceAddresses\":[\"ldaps://synthetic-directory-address-longer-than-sixty-four-bytes.invalid\"]}"
  assert_true(@utf8.encode(body).length() > 64)
  with_account_service_response(body, 0, async fn(endpoint) {
    let c = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_response_bytes=4096,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(
          c.get_external_account_provider(
            "/redfish/v1/AccountServiceBudgetTest",
          ),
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
async test "typed external provider GET enforces the operation deadline" {
  with_account_service_response("{}", 300, async fn(endpoint) {
    let c = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      timeout_ms=1500,
      operation_timeout_ms=50,
    )
    assert_true(
      try {
        ignore(
          c.get_external_account_provider(
            "/redfish/v1/AccountServiceBudgetTest",
          ),
        )
        false
      } catch {
        @moonredfish.OperationTimeout => true
        _ => false
      },
    )
  })
}

///|
async test "inline AccountService without URI decodes provider views without a request" {
  let c = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let provider : Json = {
    "@odata.id": "/redfish/v1/Providers/Inline",
    "Id": "Provider",
    "AccountProviderType": "LDAPService",
    "Priority": 0,
    "Retries": 2,
    "ServiceAddresses": ["ldaps://synthetic.invalid"],
    "ServiceEnabled": true,
    "TimeoutSeconds": 30,
  }
  for
    raw in (
      [
        { "Id": "InlineAccounts", "ServiceEnabled": true },
        {
          "Id": "InlineAccounts",
          "ServiceEnabled": true,
          "ActiveDirectory": null,
          "LDAP": null,
          "OAuth2": null,
          "TACACSplus": null,
        },
        {
          "Id": "InlineAccounts",
          "ServiceEnabled": true,
          "ActiveDirectory": provider,
          "LDAP": provider,
          "OAuth2": provider,
          "TACACSplus": provider,
        },
      ] : Array[Json]) {
    let root = @moonredfish.parse_resource("/redfish/v1/", {
      "AccountService": raw,
    })
    guard c.account_service(root) is Value(resource) else {
      fail("missing inline AccountService")
    }
    assert_eq(resource.uri, "")
    let view = resource.account_service()
    assert_eq(view.resource.json, raw)
    assert_eq(view.resource.uri, "")
    assert_eq(view.service_enabled.value(), Some(true))
    for p in [view.active_directory, view.ldap, view.oauth2, view.tacacsplus] {
      if raw is { "LDAP": Object(_), .. } {
        assert_eq(p.resource.json, provider)
        assert_eq(p.resource.uri, "/redfish/v1/Providers/Inline")
        assert_eq(p.account_provider_type.value(), Some("LDAPService"))
        assert_eq(p.priority.value(), Some(0UL))
        assert_eq(p.retries.value(), Some(2L))
        assert_eq(
          p.service_addresses.value(),
          Some(["ldaps://synthetic.invalid"]),
        )
        assert_eq(p.service_enabled.value(), Some(true))
        assert_eq(p.timeout_seconds.value(), Some(30L))
      } else {
        assert_eq(p.resource.uri, "")
        assert_eq(p.account_provider_type.value(), Some(""))
        assert_eq(p.service_enabled.value(), Some(false))
        assert_true(
          p.priority is Null &&
          p.retries is Null &&
          p.service_addresses is Null &&
          p.timeout_seconds is Null,
        )
      }
    }
    assert_true(c.account_service(root) is Null)
  }
}
