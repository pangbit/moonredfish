///|
/// Reported AccountService authentication capabilities and restrictions only.
/// External provider core and non-secret MFA settings are reported separately.
/// Reading these fields never changes authentication or derives effective privileges.
pub struct AccountService {
  resource : Resource
  active_directory : ExternalAccountProvider
  ldap : ExternalAccountProvider
  oauth2 : ExternalAccountProvider
  tacacsplus : ExternalAccountProvider
  multi_factor_auth : MultiFactorAuth
  account_lockout_counter_reset_after : Field[UInt64]
  account_lockout_counter_reset_enabled : Field[Bool]
  account_lockout_duration : Field[UInt64]
  account_lockout_threshold : Field[UInt64]
  auth_failure_logging_threshold : Field[UInt64]
  enforce_password_history_count : Field[UInt64]
  max_password_length : Field[UInt64]
  min_password_length : Field[UInt64]
  password_expiration_days : Field[Int64]
  http_basic_auth : Field[String]
  local_account_auth : Field[String]
  service_enabled : Field[Bool]
  require_change_password_action : Field[Bool]
  password_guidance_message : Field[String]
  password_guidance_message_id : Field[String]
  restricted_oem_privileges : Field[Array[String]]
  restricted_privileges : Field[Array[String]]
  supported_account_types : Field[Array[String]]
  supported_oem_account_types : Field[Array[String]]
  status : Health
}

///|
/// Selected GoFish 0.27.0 fields use Go zero values and nil/string-slice decoding.
/// HTTPBasicAuth's absent/null value is the actual Go empty string, not an inferred Enabled.
/// On the fixed 64-bit Go reference, uint/*uint map to UInt64 and *int to Int64.
/// Scalar absent/null is zero; pointer absent/null is Null, distinct from Value(0).
/// Integer wire spelling is preserved; policy relationships are not validated or applied.
/// Raw presence and unselected fields remain in resource.json.
pub fn Resource::account_service(
  self : Resource,
) -> AccountService raise RedfishError {
  let status = model_object(self.json, "Status")
  {
    resource: self,
    active_directory: embedded_account_provider(self, "ActiveDirectory"),
    ldap: embedded_account_provider(self, "LDAP"),
    oauth2: embedded_account_provider(self, "OAuth2"),
    tacacsplus: embedded_account_provider(self, "TACACSplus"),
    multi_factor_auth: parse_multi_factor_auth(self.json),
    account_lockout_counter_reset_after: model_uint(
      self.json,
      "AccountLockoutCounterResetAfter",
    ),
    account_lockout_counter_reset_enabled: model_bool(
      self.json,
      "AccountLockoutCounterResetEnabled",
    ),
    account_lockout_duration: model_optional(
      read_field(self.json, "AccountLockoutDuration", model_unsigned),
    ),
    account_lockout_threshold: model_optional(
      read_field(self.json, "AccountLockoutThreshold", model_unsigned),
    ),
    auth_failure_logging_threshold: model_uint(
      self.json,
      "AuthFailureLoggingThreshold",
    ),
    enforce_password_history_count: model_uint(
      self.json,
      "EnforcePasswordHistoryCount",
    ),
    max_password_length: model_uint(self.json, "MaxPasswordLength"),
    min_password_length: model_uint(self.json, "MinPasswordLength"),
    password_expiration_days: model_optional(
      read_field(self.json, "PasswordExpirationDays", model_integer),
    ),
    http_basic_auth: model_string(self.json, "HTTPBasicAuth"),
    local_account_auth: model_string(self.json, "LocalAccountAuth"),
    service_enabled: model_bool(self.json, "ServiceEnabled"),
    require_change_password_action: model_bool(
      self.json,
      "RequireChangePasswordAction",
    ),
    password_guidance_message: model_string(
      self.json,
      "PasswordGuidanceMessage",
    ),
    password_guidance_message_id: model_string(
      self.json,
      "PasswordGuidanceMessageId",
    ),
    restricted_oem_privileges: model_strings(
      self.json,
      "RestrictedOemPrivileges",
    ),
    restricted_privileges: model_strings(self.json, "RestrictedPrivileges"),
    supported_account_types: model_strings(self.json, "SupportedAccountTypes"),
    supported_oem_account_types: model_strings(
      self.json,
      "SupportedOEMAccountTypes",
    ),
    status: {
      json: status,
      state: model_string(status, "State"),
      health: model_string(status, "Health"),
      health_rollup: model_string(status, "HealthRollup"),
    },
  }
}

///|
/// Reads one AccountService within total-response and operation-time budgets.
/// Existing account_service(root) still returns Field[Resource]; decode its value with
/// Resource::account_service. Existing Accounts/Roles navigation accepts view.resource.
///
/// ```mbt check
/// test {
///   let view = @moonredfish.parse_resource("/redfish/v1/AccountService", {
///     "HTTPBasicAuth": "Unadvertised",
///     "ServiceEnabled": false,
///   }).account_service()
///   assert_eq(view.http_basic_auth.value(), Some("Unadvertised"))
///   assert_eq(view.max_password_length.value(), Some(0UL))
///   assert_true(view.account_lockout_duration is Null)
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     let service = client.get_account_service(uri)
///     ignore(client.accounts(service.resource))
///     ignore(client.roles(service.resource))
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::get_account_service(
  self : Client,
  path : String,
) -> AccountService {
  let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
  @async.with_timeout(
    self.operation_timeout_ms,
    async fn() { self.read_resource(path, budget~).account_service() },
    error=OperationTimeout,
  )
}
