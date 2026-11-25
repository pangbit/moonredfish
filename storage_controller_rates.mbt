///|
/// Reported resource share settings, not measured throughput or task completion.
pub struct StorageControllerRates {
  consistency_check_rate_percent : Field[UInt64]
  rebuild_rate_percent : Field[UInt64]
  transformation_rate_percent : Field[UInt64]
}

///|
/// Reads the controller's inline resource rate settings without changing them.
pub fn StorageController::controller_rates(
  self : StorageController,
) -> Field[StorageControllerRates] raise RedfishError {
  read_field(self.resource.json, "ControllerRates", json => {
    {
      consistency_check_rate_percent: read_field(json, "ConsistencyCheckRatePercent", model_unsigned),
      rebuild_rate_percent: read_field(json, "RebuildRatePercent", model_unsigned),
      transformation_rate_percent: read_field(json, "TransformationRatePercent", model_unsigned),
    }
  })
}
