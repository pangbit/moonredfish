///|
/// Reported lifetime I/O errors and current space savings for one storage pool.
pub struct StoragePoolMetrics {
  resource : Resource
  correctable_io_read_error_count : Field[Int64]
  correctable_io_write_error_count : Field[Int64]
  uncorrectable_io_read_error_count : Field[Int64]
  uncorrectable_io_write_error_count : Field[Int64]
  compression_savings_bytes : Field[Int64]
  deduplication_savings_bytes : Field[Int64]
  thin_provisioning_savings_bytes : Field[Int64]
}

///|
/// Decodes the integer lifetime I/O error counters and current savings as reported.
pub fn Resource::storage_pool_metrics(
  self : Resource,
) -> StoragePoolMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    correctable_io_read_error_count: read_field(
      json, "CorrectableIOReadErrorCount", model_integer,
    ),
    correctable_io_write_error_count: read_field(
      json, "CorrectableIOWriteErrorCount", model_integer,
    ),
    uncorrectable_io_read_error_count: read_field(
      json, "UncorrectableIOReadErrorCount", model_integer,
    ),
    uncorrectable_io_write_error_count: read_field(
      json, "UncorrectableIOWriteErrorCount", model_integer,
    ),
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
/// Reads an already-known StoragePoolMetrics URI.
pub async fn Client::get_storage_pool_metrics(
  self : Client,
  path : String,
) -> StoragePoolMetrics {
  self.get(path).storage_pool_metrics()
}

///|
/// Resolves only the selected pool's Metrics declaration.
pub async fn StoragePool::metrics(
  self : StoragePool,
  client : Client,
) -> Field[StoragePoolMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::storage_pool_metrics,
  )
}

///|
/// Reported I/O totals since the last reset or wrap. Durations retain their text.
pub struct StorageIOStatistics {
  read_io_requests : Field[Int64]
  write_io_requests : Field[Int64]
  non_io_requests : Field[Int64]
  read_hit_io_requests : Field[Int64]
  write_hit_io_requests : Field[Int64]
  read_io_kib : Field[Int64]
  write_io_kib : Field[Int64]
  read_io_request_time : Field[String]
  write_io_request_time : Field[String]
  non_io_request_time : Field[String]
}

///|
fn parse_storage_io_statistics(json : Json) -> StorageIOStatistics raise RedfishError {
  {
    read_io_requests: read_field(json, "ReadIORequests", model_integer),
    write_io_requests: read_field(json, "WriteIORequests", model_integer),
    non_io_requests: read_field(json, "NonIORequests", model_integer),
    read_hit_io_requests: read_field(json, "ReadHitIORequests", model_integer),
    write_hit_io_requests: read_field(json, "WriteHitIORequests", model_integer),
    read_io_kib: read_field(json, "ReadIOKiBytes", model_integer),
    write_io_kib: read_field(json, "WriteIOKiBytes", model_integer),
    read_io_request_time: read_field(json, "ReadIORequestTime", string_value),
    write_io_request_time: read_field(json, "WriteIORequestTime", string_value),
    non_io_request_time: read_field(json, "NonIORequestTime", string_value),
  }
}

///|
/// Reads only the statistics in this already-fetched pool metrics resource.
pub fn StoragePoolMetrics::io_statistics(
  self : StoragePoolMetrics,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}
