///|
fn key_policy_json(item : @moonredfish.KeyPolicy) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "IsDefault": parity_value(item.is_default),
      "KeyPolicyType": parity_value(item.key_policy_type),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
      "NVMeoF": {
        "CipherSuiteAllowList": account_strings(
          item.nvmeof.cipher_suite_allow_list,
        ),
        "DHGroupAllowList": account_strings(item.nvmeof.dh_group_allow_list),
        "OEMSecurityProtocolAllowList": account_strings(
          item.nvmeof.oem_security_protocol_allow_list,
        ),
        "SecureHashAllowList": account_strings(
          item.nvmeof.secure_hash_allow_list,
        ),
        "SecurityProtocolAllowList": account_strings(
          item.nvmeof.security_protocol_allow_list,
        ),
        "SecurityTransportAllowList": account_strings(
          item.nvmeof.security_transport_allow_list,
        ),
      },
    },
  }
}

///|
async fn key_policy_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/KeyPolicyTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid key policy manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is {
        "ID": String(id),
        "URI": String(uri),
        "Operation": String(operation),
        ..
      } else {
      fail("invalid key policy case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_key_policys(uri),
        key_policy_json,
      )
      continue
    }
    out[id] = {
      "ok": true,
      "error": "",
      "value": key_policy_json(c.get_key_policy(uri)),
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected key policy error")
    }
  }
  { "cases": @json.to_json(out) }
}
