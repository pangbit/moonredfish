///|
/// Returns the explicitly declared owning Storage resource, without guessing a parent URI.
pub fn StoragePool::owning_storage_resource_uri(
  self : StoragePool,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "OwningStorageResource", link_uri)
}

///|
/// Reads only the declared owning Storage summary.
pub async fn StoragePool::owning_storage_resource(
  self : StoragePool,
  client : Client,
) -> Field[Storage] {
  match self.owning_storage_resource_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).storage())
  }
}

///|
/// Returns the collection of pools directly allocated from this pool.
pub fn StoragePool::allocated_pools_uri(
  self : StoragePool,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AllocatedPools", link_uri)
}

///|
/// Lists only directly allocated pools from the declared collection, without recursion.
pub async fn StoragePool::allocated_pools(
  self : StoragePool,
  client : Client,
) -> TypedCollection[StoragePool] {
  let uri = self.allocated_pools_uri().value().unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::storage_pool)
}
