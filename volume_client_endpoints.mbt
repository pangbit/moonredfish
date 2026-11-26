///|
/// Returns the endpoint URIs in the volume's Links.ClientEndpoints array.
pub fn Volume::client_endpoint_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ClientEndpoints", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads one endpoint record per declared URI and keeps failures by URI.
pub async fn Volume::client_endpoints(
  self : Volume,
  client : Client,
) -> TypedCollection[Endpoint] {
  client.get_objects(
    self.client_endpoint_uris().value().unwrap_or([]),
    Resource::endpoint,
  )
}
