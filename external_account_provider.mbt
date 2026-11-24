///|
/// Reported external provider core settings; no authentication or provider configuration.
/// Authentication, protocol settings and RemoteRoleMapping remain in resource.json.
pub struct ExternalAccountProvider {
  resource : Resource
  account_provider_type : Field[String]
  priority : Field[UInt64]
  retries : Field[Int64]
  service_addresses : Field[Array[String]]
  service_enabled : Field[Bool]
  timeout_seconds : Field[Int64]
}

///|
/// GoFish 0.27.0 scalar strings/bools default to empty/false; nil slices stay Null.
/// Priority is *uint and Retries/TimeoutSeconds are *int on the fixed 64-bit reference.
/// No interpretation of addresses, priorities, retries or effective authentication occurs.
pub fn Resource::external_account_provider(
  self : Resource,
) -> ExternalAccountProvider raise RedfishError {
  {
    resource: self,
    account_provider_type: model_string(self.json, "AccountProviderType"),
    priority: model_optional(read_field(self.json, "Priority", model_unsigned)),
    retries: model_optional(read_field(self.json, "Retries", model_integer)),
    service_addresses: model_strings(self.json, "ServiceAddresses"),
    service_enabled: model_bool(self.json, "ServiceEnabled"),
    timeout_seconds: model_optional(
      read_field(self.json, "TimeoutSeconds", model_integer),
    ),
  }
}

///|
fn embedded_account_provider(
  service : Resource,
  key : String,
) -> ExternalAccountProvider raise RedfishError {
  let json = model_object(service.json, key)
  // Decode an inline value without treating the parent's URI as a request target.
  service_inline_resource(json).unwrap().external_account_provider()
}

///|
/// Reads one provider with the existing total-byte budget and operation deadline.
/// Does not contact ServiceAddresses or use any reported authentication material.
pub async fn Client::get_external_account_provider(
  self : Client,
  path : String,
) -> ExternalAccountProvider {
  let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
  @async.with_timeout(
    self.operation_timeout_ms,
    async fn() { self.read_resource(path, budget~).external_account_provider() },
    error=OperationTimeout,
  )
}

///|
/// Reads provider collection pages and members through the shared typed reader.
/// Nil, order, duplicates, inline members and partial per-URI failures follow that reader.
pub async fn Client::list_referenced_external_account_providers(
  self : Client,
  path : String,
) -> TypedCollection[ExternalAccountProvider] {
  self.read_typed_collection(path, Resource::external_account_provider)
}

///|
/// Follows AccountService.AdditionalExternalAccountProviders, using GoFish Link selection.
/// Embedded ActiveDirectory/LDAP/OAuth2/TACACSplus are values, not this collection.
/// Provider certificate navigation reuses certificates(provider.resource).
///
/// ```mbt check
/// test {
///   let service = @moonredfish.parse_resource("/redfish/v1/AccountService", {}).account_service()
///   assert_eq(service.ldap.account_provider_type.value(), Some(""))
///   assert_true(service.ldap.priority is Null)
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     let provider = client.get_external_account_provider(uri)
///     ignore(client.certificates(provider.resource).items)
///     ignore(client.list_referenced_external_account_providers(uri).failures)
///     ignore(client.additional_external_account_providers(service.resource).items)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::additional_external_account_providers(
  self : Client,
  service : Resource,
) -> TypedCollection[ExternalAccountProvider] {
  let path = match service.json {
    { "AdditionalExternalAccountProviders": value, .. } =>
      collection_link(value)
    _ => ""
  }
  self.list_referenced_external_account_providers(path)
}
