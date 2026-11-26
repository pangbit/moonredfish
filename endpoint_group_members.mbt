///|
/// Identity, reported protocol and status of a fabric endpoint.
pub struct Endpoint {
  uri : String
  id : String?
  name : String?
  endpoint_protocol : Field[String]
  status : Field[Health]
  priv json : Json
}

///|
/// Decodes a member record without following its fabric or transport references.
pub fn Resource::endpoint(self : Resource) -> Endpoint raise RedfishError {
  {
    uri: self.uri,
    json: self.json,
    id: self.id,
    name: self.name,
    endpoint_protocol: read_field(self.json, "EndpointProtocol", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the endpoint's own inline identifiers in declaration order.
pub fn Endpoint::identifiers(
  self : Endpoint,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.json)
}

///|
/// A connected entity's role and the identifiers reported in that same record.
pub struct EndpointConnectedEntity {
  entity_role : Field[String]
  identifiers : Field[Array[Field[VolumeIdentifier]]]
}

///|
/// Decodes the saved ConnectedEntities rows without resolving EntityLink.
pub fn Endpoint::connected_entities(
  self : Endpoint,
) -> Field[Array[Field[EndpointConnectedEntity]]] raise RedfishError {
  read_array(self.json, "ConnectedEntities", row => {
    match row {
      Null => Null
      _ =>
        Value({
          entity_role: read_field(row, "EntityRole", string_value),
          identifiers: storage_identifiers(row),
        })
    }
  })
}

///|
/// Returns member URIs from Links.Endpoints in the order declared by the group.
pub fn EndpointGroup::endpoint_uris(
  self : EndpointGroup,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Endpoints", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads one record per declared member and retains failures by URI.
pub async fn EndpointGroup::endpoints(
  self : EndpointGroup,
  client : Client,
) -> TypedCollection[Endpoint] {
  client.get_objects(
    self.endpoint_uris().value().unwrap_or([]),
    Resource::endpoint,
  )
}
