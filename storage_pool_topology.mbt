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

///|
/// Lists the pools explicitly allocated from this volume, retaining successful
/// members in order and failures by URI. Does not traverse the returned pools.
pub async fn Volume::allocated_pools(
  self : Volume,
  client : Client,
) -> TypedCollection[StoragePool] {
  let path = match self.resource.json {
    { "AllocatedPools": value, .. } => collection_link(value)
    _ => ""
  }
  client.get_collection_objects(path, Resource::storage_pool)
}

///|
/// Returns the providing pool declared by this volume, without inferring allocation.
pub fn Volume::providing_storage_pool_uri(
  self : Volume,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ProvidingStoragePool", link_uri)
}

///|
/// Reads this volume's declared providing pool, without opening its other links.
pub async fn Volume::providing_storage_pool(
  self : Volume,
  client : Client,
) -> Field[StoragePool] {
  match self.providing_storage_pool_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_storage_pool(uri))
  }
}
