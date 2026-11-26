///|
/// Current reported savings and optional I/O statistics of a storage subsystem.
pub struct StorageMetrics {
  resource : Resource
  compression_savings_bytes : Field[Int64]
  deduplication_savings_bytes : Field[Int64]
  thin_provisioning_savings_bytes : Field[Int64]
}

///|
/// Reads selected exact counters from a storage subsystem metrics resource.
pub fn Resource::storage_metrics(
  self : Resource,
) -> StorageMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    compression_savings_bytes: read_field(
      json, "CompressionSavingsBytes", model_integer,
    ),
    deduplication_savings_bytes: read_field(
      json, "DeduplicationSavingsBytes", model_integer,
    ),
    thin_provisioning_savings_bytes: read_field(
      json, "ThinProvisioningSavingsBytes", model_integer,
    ),
  }
}

///|
/// Reads a known StorageMetrics resource URI, not a StorageServiceMetrics URI.
pub async fn Client::get_storage_metrics(
  self : Client,
  path : String,
) -> StorageMetrics {
  self.get(path).storage_metrics()
}

///|
/// Resolves the metrics declared by the storage subsystem itself.
pub async fn Storage::metrics(
  self : Storage,
  client : Client,
) -> Field[StorageMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::storage_metrics,
  )
}

///|
/// Reads optional I/O totals in this already-fetched subsystem metrics resource.
pub fn StorageMetrics::io_statistics(
  self : StorageMetrics,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}

///|
/// Reads changes to the storage subsystem's reported Status.State.
pub fn StorageMetrics::state_change_count(self : StorageMetrics) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "StateChangeCount", exact_storage_inventory_count)
}
