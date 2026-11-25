///|
/// Reported file-system savings and I/O observations, independent of capacity.
pub struct FileSystemMetrics {
  resource : Resource
  compression_savings_bytes : Field[Int64]
  deduplication_savings_bytes : Field[Int64]
  thin_provisioning_savings_bytes : Field[Int64]
}

///|
/// Decodes precise reported byte savings without deriving capacity changes.
pub fn Resource::file_system_metrics(
  self : Resource,
) -> FileSystemMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    compression_savings_bytes: read_field(json, "CompressionSavingsBytes", model_integer),
    deduplication_savings_bytes: read_field(json, "DeduplicationSavingsBytes", model_integer),
    thin_provisioning_savings_bytes: read_field(json, "ThinProvisioningSavingsBytes", model_integer),
  }
}

///|
/// Reads a known file-system metrics resource without opening other resources.
pub async fn Client::get_file_system_metrics(
  self : Client,
  uri : String,
) -> FileSystemMetrics {
  self.get(uri).file_system_metrics()
}

///|
/// Reads only the file system's advertised modern Metrics resource.
pub async fn FileSystem::metrics(
  self : FileSystem,
  client : Client,
) -> Field[FileSystemMetrics] {
  client.linked_inventory_singleton(self.resource, "Metrics", Resource::file_system_metrics)
}

///|
/// Reads optional I/O observations from this already fetched metrics resource.
pub fn FileSystemMetrics::io_statistics(
  self : FileSystemMetrics,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}
