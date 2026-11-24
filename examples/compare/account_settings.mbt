///|
fn account_snmp_json(item : @moonredfish.ManagerAccount) -> Json {
  let snmp = item.snmp
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "AccountTypes": account_strings(item.account_types),
    "SNMP": {
      "AuthenticationKey": parity_value(snmp.authentication_key),
      "AuthenticationKeySet": parity_value(snmp.authentication_key_set),
      "AuthenticationProtocol": parity_value(snmp.authentication_protocol),
      "EncryptionKey": parity_value(snmp.encryption_key),
      "EncryptionKeySet": parity_value(snmp.encryption_key_set),
      "EncryptionProtocol": parity_value(snmp.encryption_protocol),
    },
  }
}

///|
async fn account_settings_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountSettingsTests").json
    is { "Cases": Array(cases), .. } else {
    fail("account settings manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("account settings case")
    }
    out[id] = try {
      match kind {
        "role" => {
          let owner = c.get(uri)
          let value : Json = match c.account_role(owner) {
            Null => { "state": "nil" }
            Value(role) =>
              { "state": "value", "value": account_role_json(role) }
            Missing => fail("unexpected missing Role result")
          }
          { "ok": true, "error": "", "value": value }
        }
        "account" =>
          {
            "ok": true,
            "error": "",
            "value": account_snmp_json(c.get_manager_account(uri)),
          }
        "direct" =>
          typed_collection_json(
            c.list_referenced_manager_accounts(uri),
            account_snmp_json,
          )
        "accounts" =>
          typed_collection_json(c.accounts(c.get(uri)), account_snmp_json)
        _ => fail("unexpected settings kind")
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected settings fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
