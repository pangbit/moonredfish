///|
/// Lists storage subsystems declared by this service root, without reading volumes.
/// Missing or null Storage does not fall back to systems, services or a guessed URI.
pub async fn Client::list_root_storage(
  self : Client,
  root : Resource,
) -> TypedCollection[Storage] {
  let uri = read_field(root.json, "Storage", link_uri).value().unwrap_or("")
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::storage)
}
