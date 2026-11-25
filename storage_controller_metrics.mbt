///|
/// Reported controller-memory errors and state changes, not physical drive errors.
pub struct StorageControllerMetrics {
  resource : Resource
  correctable_ecc_error_count : Field[Int64]
  uncorrectable_ecc_error_count : Field[Int64]
  correctable_parity_error_count : Field[Int64]
  uncorrectable_parity_error_count : Field[Int64]
  state_change_count : Field[Int64]
  lifetime_start_datetime : Field[String]
}

///|
/// Decodes exact controller counters. Use nvme_smart for embedded SMART metrics.
pub fn Resource::storage_controller_metrics(
  self : Resource,
) -> StorageControllerMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    correctable_ecc_error_count: read_field(
      json, "CorrectableECCErrorCount", model_integer,
    ),
    uncorrectable_ecc_error_count: read_field(
      json, "UncorrectableECCErrorCount", model_integer,
    ),
    correctable_parity_error_count: read_field(
      json, "CorrectableParityErrorCount", model_integer,
    ),
    uncorrectable_parity_error_count: read_field(
      json, "UncorrectableParityErrorCount", model_integer,
    ),
    state_change_count: read_field(json, "StateChangeCount", model_integer),
    lifetime_start_datetime: read_field(
      json, "LifetimeStartDateTime", string_value,
    ),
  }
}

///|
/// Reads a known StorageControllerMetrics resource URI.
pub async fn Client::get_storage_controller_metrics(
  self : Client,
  path : String,
) -> StorageControllerMetrics {
  self.get(path).storage_controller_metrics()
}

///|
/// Reads only the metrics advertised by this storage controller.
pub async fn StorageController::metrics(
  self : StorageController,
  client : Client,
) -> Field[StorageControllerMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::storage_controller_metrics,
  )
}
