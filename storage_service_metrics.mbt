///|
/// Current reported savings and optional I/O statistics of a Swordfish service.
pub struct StorageServiceMetrics {
  resource : Resource
  compression_savings_bytes : Field[Int64]
  deduplication_savings_bytes : Field[Int64]
  thin_provisioning_savings_bytes : Field[Int64]
}

///|
/// Decodes the reported byte savings independently from other resources.
pub fn Resource::storage_service_metrics(
  self : Resource,
) -> StorageServiceMetrics raise RedfishError {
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
/// Reads a known StorageServiceMetrics URI, not a subsystem metrics URI.
pub async fn Client::get_storage_service_metrics(
  self : Client,
  path : String,
) -> StorageServiceMetrics {
  self.get(path).storage_service_metrics()
}

///|
/// Resolves the metrics declared by the Swordfish service itself.
pub async fn StorageService::metrics(
  self : StorageService,
  client : Client,
) -> Field[StorageServiceMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::storage_service_metrics,
  )
}

///|
/// Reads the optional I/O statistics in this already-fetched service reading.
pub fn StorageServiceMetrics::io_statistics(
  self : StorageServiceMetrics,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}
