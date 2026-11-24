///|
fn account_strings(items : @moonredfish.Field[Array[String]]) -> Json {
  match items {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(items) => { "state": "value", "value": @json.to_json(items) }
  }
}

///|
fn account_manager_account_json(item : @moonredfish.ManagerAccount) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "AccountExpiration": parity_value(item.account_expiration),
      "EmailAddress": parity_value(item.email_address),
      "OneTimePasscodeDeliveryAddress": parity_value(
        item.one_time_passcode_delivery_address,
      ),
      "PasswordExpiration": parity_value(item.password_expiration),
      "PhoneNumber": parity_value(item.phone_number),
      "RoleId": parity_value(item.role_id),
      "UserName": parity_value(item.user_name),
      "Enabled": parity_value(item.enabled),
      "HostBootstrapAccount": parity_value(item.host_bootstrap_account),
      "Locked": parity_value(item.locked),
      "PasswordChangeRequired": parity_value(item.password_change_required),
      "SecretKeySet": parity_value(item.secret_key_set),
      "StrictAccountTypes": parity_value(item.strict_account_types),
      "AccountTypes": account_strings(item.account_types),
      "OEMAccountTypes": account_strings(item.oem_account_types),
      "MFABypass": {
        "BypassTypes": account_strings(item.mfa_bypass.bypass_types),
      },
    },
  }
}

///|
fn account_role_json(item : @moonredfish.Role) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "AlternateRoleId": parity_value(item.alternate_role_id),
      "RoleId": parity_value(item.role_id),
      "IsPredefined": parity_value(item.is_predefined),
      "Restricted": parity_value(item.restricted),
      "AssignedPrivileges": account_strings(item.assigned_privileges),
      "OemPrivileges": account_strings(item.oem_privileges),
    },
  }
}

///|
async fn account_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountTests").json is { "Cases": Array(cases), .. } else {
    fail("invalid account manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("invalid account case")
    }
    out[id] = try {
      let owner = c.get(uri)
      let mut collection_failed = false
      let result = match kind {
        "account" => account_manager_account_json(owner.manager_account())
        "role" => account_role_json(owner.role())
        "service" => certificate_resource(c.account_service(owner))
        "accounts" => {
          let accounts = c.accounts(owner)
          collection_failed = !accounts.failures.is_empty()
          match accounts.items {
            Null => { "state": "nil" }
            items => boot_items(items, account_manager_account_json)
          }
        }
        "roles" => {
          let roles = c.roles(owner)
          collection_failed = !roles.failures.is_empty()
          match roles.items {
            Null => { "state": "nil" }
            items => boot_items(items, account_role_json)
          }
        }
        "account_role" =>
          match c.account_role(owner) {
            Missing => { "state": "missing" }
            Null => { "state": "nil" }
            Value(role) =>
              { "state": "value", "value": account_role_json(role) }
          }
        "certificates" => {
          let certificates = c.certificates(owner)
          collection_failed = !certificates.failures.is_empty()
          certificate_collection_items(certificates)
        }
        _ => fail("invalid account operation")
      }
      {
        "ok": !collection_failed,
        "error": @json.to_json(
          if collection_failed {
            "collection"
          } else {
            ""
          },
        ),
        "value": result,
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": @json.null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": @json.null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": @json.null }
      _ => fail("unexpected account fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
