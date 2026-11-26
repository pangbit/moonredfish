///|
/// Identity, reported protocol and status of a fabric endpoint.
pub struct Endpoint {
  uri : String
  id : String?
  name : String?
  endpoint_protocol : Field[String]
  status : Field[Health]
}

///|
/// Decodes a member record without following its fabric or transport references.
pub fn Resource::endpoint(self : Resource) -> Endpoint raise RedfishError {
  {
    uri: self.uri,
    id: self.id,
    name: self.name,
    endpoint_protocol: read_field(self.json, "EndpointProtocol", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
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
