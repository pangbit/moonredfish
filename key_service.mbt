///|
/// Key-service metadata and its two advertised NVMe-oF collection links.
pub struct KeyService {
  resource : Resource
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv key_policies_path : String
  priv secrets_path : String
}

///|
/// Decodes KeyService metadata without reading keys or changing policy state.
///
/// ```mbt check
/// test {
///   let service = @moonredfish.parse_resource("/redfish/v1/KeyService", {
///     "@odata.type": "#KeyService.v1_0_1.KeyService",
///     "NVMeoFKeyPolicies": { "@odata.id": "/redfish/v1/KeyService/Policies" },
///     "NVMeoFSecrets": { "@odata.id": "/redfish/v1/KeyService/Secrets" },
///   }).key_service()
///   assert_eq(service.odata_type.value(), Some("#KeyService.v1_0_1.KeyService"))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_key_service(uri))
///     ignore(client.list_referenced_key_services(uri).failures)
///     ignore(service.nvmeof_key_policies(client).items)
///     ignore(service.nvmeof_secrets(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::key_service(self : Resource) -> KeyService raise RedfishError {
  let key_policies_path = match self.json {
    { "NVMeoFKeyPolicies": value, .. } => collection_link(value)
    _ => ""
  }
  let secrets_path = match self.json {
    { "NVMeoFSecrets": value, .. } => collection_link(value)
    _ => ""
  }
  {
    resource: self,
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    key_policies_path,
    secrets_path,
  }
}

///|
/// Reads one KeyService with existing byte, operation, path and transport limits.
pub async fn Client::get_key_service(
  self : Client,
  path : String,
) -> KeyService {
  self.read_service_resource(path).key_service()
}

///|
/// Reads KeyService collections through the shared partial-result reader.
pub async fn Client::list_referenced_key_services(
  self : Client,
  path : String,
) -> TypedCollection[KeyService] {
  self.read_typed_collection(path, Resource::key_service)
}

///|
/// Reads NVMeoFKeyPolicies, or returns nil items for an empty link without a GET.
pub async fn KeyService::nvmeof_key_policies(
  self : KeyService,
  client : Client,
) -> TypedCollection[KeyPolicy] {
  client.list_referenced_key_policys(self.key_policies_path)
}

///|
/// Reads NVMeoFSecrets using the existing Key decoder and collection budgets.
/// KeyString is returned unchanged and is never interpreted or used.
pub async fn KeyService::nvmeof_secrets(
  self : KeyService,
  client : Client,
) -> KeyCollection {
  client.list_referenced_keys(self.secrets_path)
}
