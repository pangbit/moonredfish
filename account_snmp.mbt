///|
/// Reported SNMP account settings. Protocol strings retain unknown values.
/// Keys are normally null on the wire; absent/null string fields use Go zero values.
/// This model never configures SNMP, converts passphrases, or uses a key.
///
/// ```mbt check
/// test {
///   let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", {
///     "SNMP": { "AuthenticationProtocol": "HMAC_SHA96", "EncryptionKeySet": true },
///   }).manager_account()
///   assert_eq(account.snmp.authentication_protocol.value(), Some("HMAC_SHA96"))
///   assert_eq(account.snmp.encryption_key_set.value(), Some(true))
/// }
/// ```
pub struct SNMPUserInfo {
  json : Json
  authentication_key : Field[String]
  authentication_key_set : Field[Bool]
  authentication_protocol : Field[String]
  encryption_key : Field[String]
  encryption_key_set : Field[Bool]
  encryption_protocol : Field[String]
}

///|
/// ManagerAccount.SNMP is a zero struct when absent/null, as in GoFish 0.27.0.
/// Original presence remains in the account resource JSON.
fn parse_snmp_user_info(json : Json) -> SNMPUserInfo raise RedfishError {
  {
    json,
    authentication_key: model_string(json, "AuthenticationKey"),
    authentication_key_set: model_bool(json, "AuthenticationKeySet"),
    authentication_protocol: model_string(json, "AuthenticationProtocol"),
    encryption_key: model_string(json, "EncryptionKey"),
    encryption_key_set: model_bool(json, "EncryptionKeySet"),
    encryption_protocol: model_string(json, "EncryptionProtocol"),
  }
}
