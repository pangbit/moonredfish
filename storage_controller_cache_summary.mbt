///|
/// Reported cache sizing and its own status on one storage controller.
pub struct StorageControllerCacheSummary {
  total_size_mib : Field[UInt64]
  persistent_size_mib : Field[UInt64]
  status : Field[Health]
}

///|
/// Reads inline cache observations without assuming a policy or durability.
pub fn StorageController::cache_summary(
  self : StorageController,
) -> Field[StorageControllerCacheSummary] raise RedfishError {
  read_field(self.resource.json, "CacheSummary", json => {
    {
      total_size_mib: read_field(json, "TotalCacheSizeMiB", model_unsigned),
      persistent_size_mib: read_field(json, "PersistentCacheSizeMiB", model_unsigned),
      status: read_field(json, "Status", parse_health),
    }
  })
}
