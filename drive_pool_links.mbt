///|
/// Returns only the storage pools this drive explicitly declares it belongs to.
pub fn Drive::storage_pool_uris(
  self : Drive,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "StoragePools", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads declared pool summaries without opening their allocations or spares.
pub async fn Drive::storage_pools(
  self : Drive,
  client : Client,
) -> TypedCollection[StoragePool] {
  client.get_objects(
    self.storage_pool_uris().value().unwrap_or([]),
    Resource::storage_pool,
  )
}

///|
/// Returns only drives declared as dedicated spares for this pool.
pub fn StoragePool::dedicated_spare_drive_uris(
  self : StoragePool,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "DedicatedSpareDrives", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the pool's declared spare drives, never volume or inferred spares.
pub async fn StoragePool::dedicated_spare_drives(
  self : StoragePool,
  client : Client,
) -> TypedCollection[Drive] {
  client.get_objects(
    self.dedicated_spare_drive_uris().value().unwrap_or([]),
    Resource::drive,
  )
}
