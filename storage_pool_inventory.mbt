///|
/// Reported byte counts for one capacity category.
pub struct StorageCapacityInfo {
  allocated_bytes : Field[Int64]
  consumed_bytes : Field[Int64]
  guaranteed_bytes : Field[Int64]
  provisioned_bytes : Field[Int64]
}

///|
/// Reported capacity categories, without computed totals or utilization.
pub struct StoragePoolCapacity {
  data : Field[StorageCapacityInfo]
  metadata : Field[StorageCapacityInfo]
  snapshot : Field[StorageCapacityInfo]
  is_thin_provisioned : Field[Bool]
}

///|
/// Selected storage pool health and capacity.
pub struct StoragePool {
  resource : Resource
  capacity : Field[StoragePoolCapacity]
  status : Field[Health]
}

///|
fn parse_storage_capacity_info(json : Json) -> StorageCapacityInfo raise RedfishError {
  {
    allocated_bytes: read_field(json, "AllocatedBytes", model_integer),
    consumed_bytes: read_field(json, "ConsumedBytes", model_integer),
    guaranteed_bytes: read_field(json, "GuaranteedBytes", model_integer),
    provisioned_bytes: read_field(json, "ProvisionedBytes", model_integer),
  }
}

///|
fn parse_storage_pool_capacity(json : Json) -> StoragePoolCapacity raise RedfishError {
  {
    data: read_field(json, "Data", parse_storage_capacity_info),
    metadata: read_field(json, "Metadata", parse_storage_capacity_info),
    snapshot: read_field(json, "Snapshot", parse_storage_capacity_info),
    is_thin_provisioned: read_field(json, "IsThinProvisioned", bool_value),
  }
}

///|
/// Decodes just the reported capacity and health, without following allocations.
pub fn Resource::storage_pool(self : Resource) -> StoragePool raise RedfishError {
  {
    resource: self,
    capacity: read_field(self.json, "Capacity", parse_storage_pool_capacity),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the legacy report of compression in use, deprecated in v1.6.0.
pub fn StoragePool::compressed(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Compressed", bool_value)
}

///|
/// Reads whether compression is enabled on this pool.
pub fn StoragePool::compression_enabled(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "CompressionEnabled", bool_value)
}

///|
/// Reads the legacy report of deduplication in use, deprecated in v1.6.0.
pub fn StoragePool::deduplicated(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Deduplicated", bool_value)
}

///|
/// Reads whether deduplication is enabled on this pool.
pub fn StoragePool::deduplication_enabled(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "DeduplicationEnabled", bool_value)
}

///|
/// Reads this pool's compression default for newly allocated child resources.
pub fn StoragePool::default_compression_behavior(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "DefaultCompressionBehavior", bool_value)
}

///|
/// Reads this pool's deduplication default for newly allocated child resources.
pub fn StoragePool::default_deduplication_behavior(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "DefaultDeduplicationBehavior", bool_value)
}

///|
/// Reads the maximum block size in bytes reported by this pool.
pub fn StoragePool::max_block_size_bytes(
  self : StoragePool,
) -> Field[UInt64] raise RedfishError {
  read_field(self.resource.json, "MaxBlockSizeBytes", model_unsigned)
}

///|
/// Reads the deprecated BlockSizeBytes property as reported by this pool.
pub fn StoragePool::block_size_bytes(
  self : StoragePool,
) -> Field[UInt64] raise RedfishError {
  read_field(self.resource.json, "BlockSizeBytes", model_unsigned)
}

///|
/// Reads the pool's single inline durable identifier.
pub fn StoragePool::identifier(
  self : StoragePool,
) -> Field[VolumeIdentifier] raise RedfishError {
  read_field(self.resource.json, "Identifier", decode_durable_identifier)
}

///|
/// Reads the legacy PoolType array, deprecated in StoragePool v1.7.0.
pub fn StoragePool::pool_type(
  self : StoragePool,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "PoolType", nullable_string_value)
}

///|
/// Reads the pool types this storage pool reports it supports.
pub fn StoragePool::supported_pool_types(
  self : StoragePool,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "SupportedPoolTypes", nullable_string_value)
}

///|
/// Reads the allocation policies this storage pool reports it supports.
pub fn StoragePool::supported_provisioning_policies(
  self : StoragePool,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "SupportedProvisioningPolicies", nullable_string_value)
}

///|
/// Reads the RAID types this storage pool reports it supports.
pub fn StoragePool::supported_raid_types(
  self : StoragePool,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "SupportedRAIDTypes", nullable_string_value)
}

///|
/// Reads a storage pool at an already-known URI.
pub async fn Client::get_storage_pool(self : Client, path : String) -> StoragePool {
  self.get(path).storage_pool()
}

///|
/// Lists only the pools advertised by this storage service.
pub async fn StorageService::storage_pools(
  self : StorageService,
  client : Client,
) -> TypedCollection[StoragePool] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(self.storage_pools_uri.value().unwrap_or(""), Resource::storage_pool)
}

///|
/// Returns the pool's own collection declaration, not the service-wide volumes.
pub fn StoragePool::allocated_volumes_uri(
  self : StoragePool,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AllocatedVolumes", link_uri)
}

///|
/// Lists volumes already reported as allocated from this pool.
pub async fn StoragePool::allocated_volumes(
  self : StoragePool,
  client : Client,
) -> TypedCollection[Volume] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.allocated_volumes_uri().value().unwrap_or(""),
    Resource::volume,
  )
}

///|
/// The pool collection declared by this storage subsystem, if reported.
pub fn Storage::storage_pools_uri(
  self : Storage,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "StoragePools", link_uri)
}

///|
/// Lists pools advertised by this storage subsystem, not by the service root.
pub async fn Storage::storage_pools(
  self : Storage,
  client : Client,
) -> TypedCollection[StoragePool] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.storage_pools_uri().value().unwrap_or(""),
    Resource::storage_pool,
  )
}

///|
/// Returns the storage pool's reported remaining percentage without deriving it.
pub fn StoragePool::remaining_capacity_percent(
  self : StoragePool,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RemainingCapacityPercent", model_integer)
}

///|
/// Returns the capacity-source rows supplied on this pool, without following providers.
pub fn StoragePool::capacity_sources(
  self : StoragePool,
) -> Field[Array[StorageCapacitySource]] raise RedfishError {
  read_array(self.resource.json, "CapacitySources", parse_storage_capacity_source)
}

///|
/// Returns the pool's reported source count independently of the supplied rows.
pub fn StoragePool::capacity_sources_count(
  self : StoragePool,
) -> Field[Int64] raise RedfishError {
  read_field(
    self.resource.json, "CapacitySources@odata.count", storage_inventory_count,
  )
}
