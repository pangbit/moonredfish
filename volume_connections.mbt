///|
/// Returns the record URIs declared in the volume's top-level Connections array.
pub fn Volume::connection_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "Connections", value => collection_link(value))
}

///|
/// Reads the declared connection records in order and retains failures by URI.
pub async fn Volume::connections(
  self : Volume,
  client : Client,
) -> TypedCollection[Connection] {
  client.get_objects(
    self.connection_uris().value().unwrap_or([]),
    Resource::connection,
  )
}
