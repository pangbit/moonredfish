///|
async test "service singleton nil links make no request" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        {
          "AccountService": null,
          "CertificateService": null,
          "CertificateLocations": null,
        },
        {
          "AccountService": { "@odata.id": "" },
          "CertificateService": { "href": "" },
          "CertificateLocations": {
            "@odata.id": "",
            "href": "/redfish/v1/MustNotFetch",
          },
        },
      ] : Array[Json]) {
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    assert_true(client.account_service(owner) is Null)
    assert_true(client.certificate_service(owner) is Null)
    assert_true(client.certificate_locations(owner) is Null)
    assert_eq(owner.json, raw)
  }
}

///|
async test "inline service resources are consumed once per owner without mutating JSON" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let raw : Json = {
    "AccountService": { "Id": "InlineAccounts", "Name": "Synthetic accounts" },
    "CertificateService": { "Id": "InlineService", "Name": "Synthetic service" },
    "CertificateLocations": {
      "Id": "InlineLocations",
      "Name": "Synthetic locations",
    },
  }
  let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
  let owner_copy = owner
  guard client.account_service(owner) is Value(account) else {
    fail("inline account service")
  }
  assert_eq(account.uri, "")
  assert_eq(account.id, Some("InlineAccounts"))
  assert_true(client.account_service(owner_copy) is Null)
  assert_true(client.certificate_service(owner) is Value(_))
  assert_true(client.certificate_service(owner_copy) is Null)
  assert_true(client.certificate_locations(owner) is Value(_))
  assert_true(client.certificate_locations(owner_copy) is Null)
  assert_eq(owner.json, raw)
  let nested = @moonredfish.parse_resource("/redfish/v1/", {
    "CertificateService": {
      "Id": "Service",
      "CertificateLocations": { "Id": "Locations" },
    },
  })
  guard client.certificate_service(nested) is Value(service) else {
    fail("nested service")
  }
  assert_true(client.certificate_locations(service) is Value(_))
  assert_true(client.certificate_locations(service) is Null)
  let fresh = @moonredfish.parse_resource("/redfish/v1/", raw)
  assert_true(client.account_service(fresh) is Value(_))
}

///|
async fn read_singleton_for_test(
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  key : String,
) -> Unit {
  match key {
    "AccountService" => ignore(client.account_service(owner))
    "CertificateService" => ignore(client.certificate_service(owner))
    "CertificateLocations" => ignore(client.certificate_locations(owner))
    _ => fail("unknown singleton test key")
  }
}

///|
fn singleton_budget_cases() -> Array[(String, Json, Int32)] {
  let path = "/redfish/v1/AccountServiceBudgetTest"
  [
    ("AccountService", { "@odata.id": @json.to_json(path) }, 1),
    (
      "AccountService",
      {
        "@odata.id": @json.to_json(path),
        "@odata.type": "#Synthetic.v1_0_0.DecoratedLink",
      },
      1,
    ),
    ("AccountService", { "@odata.id": @json.to_json(path), "Id": "Inline" }, 2),
    (
      "CertificateService",
      {
        "@odata.id": @json.to_json(path),
        "@odata.type": "#Synthetic.v1_0_0.DecoratedLink",
      },
      1,
    ),
    (
      "CertificateLocations",
      { "@odata.id": @json.to_json(path), "Id": "Inline" },
      2,
    ),
  ]
}

///|
async test "service singleton GETs enforce the total response byte budget" {
  let body = "{\"Id\":\"Fetched\",\"Name\":\"singleton response exceeding the configured sixty-four-byte total budget\"}"
  assert_true(@utf8.encode(body).length() > 64)
  for (key, link, calls) in singleton_budget_cases() {
    with_account_service_response(body, 0, async fn(endpoint) {
      let client = @moonredfish.Client::new(
        endpoint,
        allow_loopback_http=true,
        max_response_bytes=4096,
        max_total_response_bytes=64,
      )
      let owner_json : Map[String, Json] = Map([])
      owner_json[key] = link
      let owner = @moonredfish.parse_resource(
        "/redfish/v1/",
        @json.to_json(owner_json),
      )
      assert_true(
        try {
          for _ in 0..<calls {
            read_singleton_for_test(client, owner, key)
          }
          false
        } catch {
          @moonredfish.TotalResponseTooLarge => true
          _ => false
        },
      )
    })
  }
}

///|
async test "service singleton GETs enforce the operation deadline" {
  for (key, link, calls) in singleton_budget_cases() {
    with_account_service_response("{\"Id\":\"Fetched\"}", 300, async fn(
      endpoint,
    ) {
      let client = @moonredfish.Client::new(
        endpoint,
        allow_loopback_http=true,
        timeout_ms=1500,
        operation_timeout_ms=50,
      )
      let owner_json : Map[String, Json] = Map([])
      owner_json[key] = link
      let owner = @moonredfish.parse_resource(
        "/redfish/v1/",
        @json.to_json(owner_json),
      )
      assert_true(
        try {
          for _ in 0..<calls {
            read_singleton_for_test(client, owner, key)
          }
          false
        } catch {
          @moonredfish.OperationTimeout => true
          _ => false
        },
      )
    })
  }
}
