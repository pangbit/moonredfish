///|
/// Returns the spare sets directly declared on this storage service.
pub fn StorageService::spare_resource_set_uris(
  self : StorageService,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "SpareResourceSets", link_uri)
}

///|
/// Reads only the service's explicitly declared spare-set summaries.
pub async fn StorageService::spare_resource_sets(
  self : StorageService,
  client : Client,
) -> TypedCollection[SpareResourceSet] {
  client.get_objects(
    self.spare_resource_set_uris().value().unwrap_or([]),
    Resource::spare_resource_set,
  )
}

///|
/// Reads a known spare-set collection without opening member drives or replacements.
pub async fn Client::list_referenced_spare_resource_sets(
  self : Client,
  uri : String,
) -> TypedCollection[SpareResourceSet] {
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::spare_resource_set)
}
