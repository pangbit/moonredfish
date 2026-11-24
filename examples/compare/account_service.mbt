///|
fn account_service_json(item : @moonredfish.AccountService) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "HTTPBasicAuth": parity_value(item.http_basic_auth),
      "LocalAccountAuth": parity_value(item.local_account_auth),
      "ServiceEnabled": parity_value(item.service_enabled),
      "RequireChangePasswordAction": parity_value(
        item.require_change_password_action,
      ),
      "PasswordGuidanceMessage": parity_value(item.password_guidance_message),
      "PasswordGuidanceMessageId": parity_value(
        item.password_guidance_message_id,
      ),
      "RestrictedOemPrivileges": account_strings(item.restricted_oem_privileges),
      "RestrictedPrivileges": account_strings(item.restricted_privileges),
      "SupportedAccountTypes": account_strings(item.supported_account_types),
      "SupportedOEMAccountTypes": account_strings(
        item.supported_oem_account_types,
      ),
      "Status": {
        "State": parity_value(item.status.state),
        "Health": parity_value(item.status.health),
        "HealthRollup": parity_value(item.status.health_rollup),
      },
    },
  }
}

///|
async fn account_service_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountServiceReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("account service manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("account service case")
    }
    out[id] = try {
      let service = c.get_account_service(uri)
      let value : Json = match kind {
        "service" => account_service_json(service)
        "accounts" =>
          {
            "service": account_service_json(service),
            "collection": typed_collection_json(c.accounts(service.resource), account => {
              (
                {
                  "uri": @json.to_json(account.resource.uri),
                  "id": optional(account.resource.id),
                } : Json)
            }),
          }
        "roles" =>
          {
            "service": account_service_json(service),
            "collection": typed_collection_json(c.roles(service.resource), role => {
              (
                {
                  "uri": @json.to_json(role.resource.uri),
                  "id": optional(role.resource.id),
                } : Json)
            }),
          }
        _ => fail("account service kind")
      }
      { "ok": true, "error": "", "value": value }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected account service error")
    }
  }
  { "cases": @json.to_json(out) }
}
