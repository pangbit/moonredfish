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
/// Reads this saved FileSystem's root IOStatistics, deprecated in v1.4.0.
pub fn FileSystem::embedded_io_statistics(
  self : FileSystem,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}

///|
/// Reads this saved Volume's root IOStatistics, deprecated in v1.10.0.
pub fn Volume::embedded_io_statistics(
  self : Volume,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}

///|
/// Reads this saved StoragePool's root IOStatistics, deprecated in v1.9.0.
pub fn StoragePool::embedded_io_statistics(
  self : StoragePool,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}

///|
/// Reads this saved StorageService's root IOStatistics, deprecated in v1.7.0.
pub fn StorageService::embedded_io_statistics(
  self : StorageService,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}
