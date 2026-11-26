///|
/// A Redfish connection record and its reported group references.
pub struct Connection {
  uri : String
  id : String?
  name : String?
  connection_type : Field[String]
  initiator_endpoint_group_uris : Field[Array[String]]
  target_endpoint_group_uris : Field[Array[String]]
}

///|
fn connection_group_uris(value : Json) -> Array[String] raise RedfishError {
  typed_collection_array(value).map(collection_link)
}

///|
/// Decodes the two independently declared group lists in their original order.
pub fn Resource::connection(self : Resource) -> Connection raise RedfishError {
  {
    uri: self.uri,
    id: self.id,
    name: self.name,
    connection_type: read_field(self.json, "ConnectionType", string_value),
    initiator_endpoint_group_uris: nested_field(
      self.json,
      "Links",
      "InitiatorEndpointGroups",
      connection_group_uris,
    ),
    target_endpoint_group_uris: nested_field(
      self.json,
      "Links",
      "TargetEndpointGroups",
      connection_group_uris,
    ),
  }
}

///|
/// Lists records in the declared Connections collection. Group URIs remain references.
pub async fn StorageService::connections(
  self : StorageService,
  client : Client,
) -> TypedCollection[Connection] {
  self.read_declared_collection(client, "Connections", Resource::connection)
}
