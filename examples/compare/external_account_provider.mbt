///|
fn provider_json(p : @moonredfish.ExternalAccountProvider) -> Json {
  {
    "AccountProviderType": parity_value(p.account_provider_type),
    "Priority": policy_unsigned_json(p.priority),
    "Retries": policy_signed_json(p.retries),
    "ServiceAddresses": account_strings(p.service_addresses),
    "ServiceEnabled": parity_value(p.service_enabled),
    "TimeoutSeconds": policy_signed_json(p.timeout_seconds),
  }
}

///|
async fn external_provider_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/ExternalProviderTests").json
    is { "Cases": Array(cases), .. } else {
    fail("provider manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("provider case")
    }
    out[id] = try {
      match kind {
        "list" =>
          typed_collection_json(
            c.list_referenced_external_account_providers(uri),
            provider_json,
          )
        "additional" => {
          let s = c.get_account_service(uri)
          typed_collection_json(
            c.additional_external_account_providers(s.resource),
            provider_json,
          )
        }
        "embedded" => {
          let s = c.get_account_service(uri)
          {
            "ok": true,
            "error": "",
            "value": {
              "ActiveDirectory": provider_json(s.active_directory),
              "LDAP": provider_json(s.ldap),
              "OAuth2": provider_json(s.oauth2),
              "TACACSplus": provider_json(s.tacacsplus),
            },
          }
        }
        "certificates" => {
          let p = c.get_external_account_provider(uri)
          typed_collection_json(c.certificates(p.resource), cert => {
            (
              {
                "uri": @json.to_json(cert.resource.uri),
                "id": optional(cert.resource.id),
              } : Json)
          })
        }
        "get" =>
          {
            "ok": true,
            "error": "",
            "value": provider_json(c.get_external_account_provider(uri)),
          }
        _ => fail("provider kind")
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected provider error")
    }
  }
  { "cases": @json.to_json(out) }
}
