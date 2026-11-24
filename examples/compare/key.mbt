///|
fn key_oem(field : @moonredfish.Field[Json]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) => { "state": "value", "value": value }
  }
}

///|
fn key_json(item : @moonredfish.Key) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "KeyString": parity_value(item.key_string),
      "KeyType": parity_value(item.key_type),
      "UserDescription": parity_value(item.user_description),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
      "NVMeoF": {
        "HostKeyId": parity_value(item.nvmeof.host_key_id),
        "NQN": parity_value(item.nvmeof.nqn),
        "OEMSecurityProtocolType": parity_value(
          item.nvmeof.oem_security_protocol_type,
        ),
        "SecureHashAllowList": account_strings(
          item.nvmeof.secure_hash_allow_list,
        ),
        "SecurityProtocolType": parity_value(item.nvmeof.security_protocol_type),
      },
      "SSH": {
        "Comment": parity_value(item.ssh.comment),
        "Fingerprint": parity_value(item.ssh.fingerprint),
        "RemoteServerHostName": parity_value(item.ssh.remote_server_host_name),
      },
    },
  }
}

///|
async fn key_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/KeyTests").json is { "Cases": Array(cases), .. } else {
    fail("invalid key manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe is { "ID": String(id), "URI": String(uri), .. } else {
      fail("invalid key case")
    }
    out[id] = try {
      let key = c.get_key(uri)
      { "ok": true, "error": "", "value": key_json(key) }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": @json.null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": @json.null }
      _ => fail("unexpected key fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
