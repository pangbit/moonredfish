///|
/// Reported drive counters and operating time. Integer counters retain exact
/// signed 64-bit values, matching the pinned reference's native integer width.
pub struct DriveMetrics {
  resource : Resource
  bad_block_count : Field[Int64]
  correctable_read_error_count : Field[Int64]
  correctable_write_error_count : Field[Int64]
  uncorrectable_read_error_count : Field[Int64]
  uncorrectable_write_error_count : Field[Int64]
  native_command_queue_depth : Field[Int64]
  read_io_kibibytes : Field[Int64]
  write_io_kibibytes : Field[Int64]
  lifetime_start_datetime : Field[String]
  power_on_hours : Field[Double]
}

///|
/// Decodes generic counts. Use nvme_smart to read the optional embedded SMART metrics.
pub fn Resource::drive_metrics(
  self : Resource,
) -> DriveMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    bad_block_count: read_field(json, "BadBlockCount", model_integer),
    correctable_read_error_count: read_field(
      json, "CorrectableIOReadErrorCount", model_integer,
    ),
    correctable_write_error_count: read_field(
      json, "CorrectableIOWriteErrorCount", model_integer,
    ),
    uncorrectable_read_error_count: read_field(
      json, "UncorrectableIOReadErrorCount", model_integer,
    ),
    uncorrectable_write_error_count: read_field(
      json, "UncorrectableIOWriteErrorCount", model_integer,
    ),
    native_command_queue_depth: read_field(
      json, "NativeCommandQueueDepth", model_integer,
    ),
    read_io_kibibytes: read_field(json, "ReadIOKiBytes", model_integer),
    write_io_kibibytes: read_field(json, "WriteIOKiBytes", model_integer),
    lifetime_start_datetime: read_field(
      json, "LifetimeStartDateTime", string_value,
    ),
    power_on_hours: read_field(json, "PowerOnHours", number_value),
  }
}

///|
/// Reads a DriveMetrics resource at its known URI.
pub async fn Client::get_drive_metrics(
  self : Client,
  path : String,
) -> DriveMetrics {
  self.get(path).drive_metrics()
}

///|
/// Reads only the metrics resource advertised by this physical drive.
pub async fn Drive::metrics(
  self : Drive,
  client : Client,
) -> Field[DriveMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::drive_metrics,
  )
}
