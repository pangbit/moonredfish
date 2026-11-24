///|
/// Reported account/role metadata, not an authorization decision or credential source.
pub struct ManagerAccount {
  resource : Resource
  account_expiration : Field[String]
  email_address : Field[String]
  one_time_passcode_delivery_address : Field[String]
  password_expiration : Field[String]
  phone_number : Field[String]
  role_id : Field[String]
  user_name : Field[String]
  enabled : Field[Bool]
  host_bootstrap_account : Field[Bool]
  locked : Field[Bool]
  password_change_required : Field[Bool]
  secret_key_set : Field[Bool]
  strict_account_types : Field[Bool]
  account_types : Field[Array[String]]
  oem_account_types : Field[Array[String]]
  mfa_bypass : MFABypass
  snmp : SNMPUserInfo
}

///|
pub fn Resource::manager_account(
  self : Resource,
) -> ManagerAccount raise RedfishError {
  {
    resource: self,
    account_expiration: model_string(self.json, "AccountExpiration"),
    email_address: model_string(self.json, "EmailAddress"),
    one_time_passcode_delivery_address: model_string(
      self.json,
      "OneTimePasscodeDeliveryAddress",
    ),
    password_expiration: model_string(self.json, "PasswordExpiration"),
    phone_number: model_string(self.json, "PhoneNumber"),
    role_id: model_string(self.json, "RoleId"),
    user_name: model_string(self.json, "UserName"),
    enabled: model_bool(self.json, "Enabled"),
    host_bootstrap_account: model_bool(self.json, "HostBootstrapAccount"),
    locked: model_bool(self.json, "Locked"),
    password_change_required: model_bool(self.json, "PasswordChangeRequired"),
    secret_key_set: model_bool(self.json, "SecretKeySet"),
    strict_account_types: model_bool(self.json, "StrictAccountTypes"),
    account_types: model_strings(self.json, "AccountTypes"),
    oem_account_types: model_strings(self.json, "OEMAccountTypes"),
    mfa_bypass: parse_mfa_bypass(model_object(self.json, "MFABypass")),
    snmp: parse_snmp_user_info(model_object(self.json, "SNMP")),
  }
}

///|
/// Reported account/role metadata, not an authorization decision or credential source.
pub struct Role {
  resource : Resource
  alternate_role_id : Field[String]
  role_id : Field[String]
  is_predefined : Field[Bool]
  restricted : Field[Bool]
  assigned_privileges : Field[Array[String]]
  oem_privileges : Field[Array[String]]
}

///|
pub fn Resource::role(self : Resource) -> Role raise RedfishError {
  {
    resource: self,
    alternate_role_id: model_string(self.json, "AlternateRoleId"),
    role_id: model_string(self.json, "RoleId"),
    is_predefined: model_bool(self.json, "IsPredefined"),
    restricted: model_bool(self.json, "Restricted"),
    assigned_privileges: model_strings(self.json, "AssignedPrivileges"),
    oem_privileges: model_strings(self.json, "OemPrivileges"),
  }
}

///|
/// Reported bypass types only; reading this data never changes MFA policy.
pub struct MFABypass {
  json : Json
  bypass_types : Field[Array[String]]
}

///|
fn parse_mfa_bypass(json : Json) -> MFABypass raise RedfishError {
  { json, bypass_types: model_strings(json, "BypassTypes"), }
}
