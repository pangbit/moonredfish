///|
test "account SNMP reports independent protocol and key-set values" {
  let raw : Json = {
    "AccountTypes": ["SNMP", "Redfish"],
    "SNMP": {
      "AuthenticationProtocol": "FutureAuthentication",
      "AuthenticationKey": null,
      "AuthenticationKeySet": true,
      "EncryptionProtocol": "CFB128_AES128",
      "EncryptionKey": null,
      "EncryptionKeySet": false,
      "Oem": { "Synthetic": true },
    },
  }
  let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw).manager_account()
  assert_eq(account.resource.json, raw)
  assert_eq(
    account.snmp.authentication_protocol.value(),
    Some("FutureAuthentication"),
  )
  assert_eq(account.snmp.authentication_key_set.value(), Some(true))
  assert_eq(account.snmp.encryption_protocol.value(), Some("CFB128_AES128"))
  assert_eq(account.snmp.encryption_key_set.value(), Some(false))
  assert_eq(account.snmp.authentication_key.value(), Some(""))
  assert_eq(account.snmp.encryption_key.value(), Some(""))
  assert_true(account.snmp.json is { "AuthenticationKey": Null, "Oem": _, .. })
}

///|
test "account SNMP absent null empty and scalar nulls use Go zero struct" {
  for
    raw in (
      [
        {},
        { "SNMP": null },
        { "SNMP": {} },
        {
          "SNMP": {
            "AuthenticationKey": null,
            "AuthenticationKeySet": null,
            "AuthenticationProtocol": null,
            "EncryptionKey": null,
            "EncryptionKeySet": null,
            "EncryptionProtocol": null,
          },
        },
      ] : Array[Json]) {
    let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw).manager_account()
    let snmp = account.snmp
    assert_eq(account.resource.json, raw)
    assert_eq(snmp.authentication_key.value(), Some(""))
    assert_eq(snmp.authentication_key_set.value(), Some(false))
    assert_eq(snmp.authentication_protocol.value(), Some(""))
    assert_eq(snmp.encryption_key.value(), Some(""))
    assert_eq(snmp.encryption_key_set.value(), Some(false))
    assert_eq(snmp.encryption_protocol.value(), Some(""))
  }
}

///|
test "account SNMP rejects malformed selected settings" {
  for
    value in (
      [
        "bad",
        { "AuthenticationProtocol": false },
        { "EncryptionKeySet": "false" },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Accounts/demo", {
            "SNMP": value,
          }).manager_account(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}
