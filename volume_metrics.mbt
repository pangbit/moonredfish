///|
/// Measurements reported by a volume.
pub struct VolumeMetrics {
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
/// Decodes reported integer I/O errors and byte savings from a volume reading.
pub fn Resource::volume_metrics(
  self : Resource,
) -> VolumeMetrics raise RedfishError {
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
/// Reads an already-known VolumeMetrics URI.
pub async fn Client::get_volume_metrics(
  self : Client,
  path : String,
) -> VolumeMetrics {
  self.get(path).volume_metrics()
}

///|
/// Resolves only the selected volume's Metrics declaration.
pub async fn Volume::metrics(
  self : Volume,
  client : Client,
) -> Field[VolumeMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::volume_metrics,
  )
}

///|
/// Reads statistics present in this already-fetched volume metrics resource.
pub fn VolumeMetrics::io_statistics(
  self : VolumeMetrics,
) -> Field[StorageIOStatistics] raise RedfishError {
  read_field(self.resource.json, "IOStatistics", parse_storage_io_statistics)
}

///|
/// Reads completed consistency checks over the lifetime of this volume.
pub fn VolumeMetrics::consistency_check_count(self : VolumeMetrics) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "ConsistencyCheckCount", exact_storage_inventory_count)
}

///|
/// Reads consistency check errors over the lifetime of this volume.
pub fn VolumeMetrics::consistency_check_error_count(self : VolumeMetrics) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "ConsistencyCheckErrorCount", exact_storage_inventory_count)
}

///|
/// Reads rebuild errors over the lifetime of this volume.
pub fn VolumeMetrics::rebuild_error_count(self : VolumeMetrics) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RebuildErrorCount", exact_storage_inventory_count)
}

///|
/// Reads changes to this volume's reported Status.State.
pub fn VolumeMetrics::state_change_count(self : VolumeMetrics) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "StateChangeCount", exact_storage_inventory_count)
}
