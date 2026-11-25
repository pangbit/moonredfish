///|
/// Selected diagnostic observations reported by one manager.
pub struct ManagerDiagnosticData {
  resource : Resource
  service_root_uptime_seconds : Field[Double]
  free_storage_space_kib : Field[Int64]
}

///|
/// Independent boot-stage durations in seconds, without an inferred total.
pub struct ManagerBootTimeStatistics {
  firmware_time_seconds : Field[Double]
  initrd_time_seconds : Field[Double]
  kernel_time_seconds : Field[Double]
  loader_time_seconds : Field[Double]
  user_space_time_seconds : Field[Double]
}

///|
/// Decodes reported uptime and free storage only, not process-level data.
pub fn Resource::manager_diagnostic_data(
  self : Resource,
) -> ManagerDiagnosticData raise RedfishError {
  let json = self.json
  {
    resource: self,
    service_root_uptime_seconds: read_field(
      json, "ServiceRootUptimeSeconds", number_value,
    ),
    free_storage_space_kib: read_field(
      json, "FreeStorageSpaceKiB", model_integer,
    ),
  }
}

///|
/// Reads an already-known ManagerDiagnosticData URI.
pub async fn Client::get_manager_diagnostic_data(
  self : Client,
  path : String,
) -> ManagerDiagnosticData {
  self.get(path).manager_diagnostic_data()
}

///|
/// Resolves just this manager's explicitly reported diagnostic resource.
pub async fn ManagerInfo::diagnostic_data(
  self : ManagerInfo,
  client : Client,
) -> Field[ManagerDiagnosticData] {
  client.linked_inventory_singleton(
    self.resource,
    "ManagerDiagnosticData",
    Resource::manager_diagnostic_data,
  )
}

///|
/// Decodes optional boot-stage durations from this already-fetched observation.
pub fn ManagerDiagnosticData::boot_time_statistics(
  self : ManagerDiagnosticData,
) -> Field[ManagerBootTimeStatistics] raise RedfishError {
  read_field(self.resource.json, "BootTimeStatistics", value => {
    {
      firmware_time_seconds: read_field(value, "FirmwareTimeSeconds", number_value),
      initrd_time_seconds: read_field(value, "InitrdTimeSeconds", number_value),
      kernel_time_seconds: read_field(value, "KernelTimeSeconds", number_value),
      loader_time_seconds: read_field(value, "LoaderTimeSeconds", number_value),
      user_space_time_seconds: read_field(value, "UserSpaceTimeSeconds", number_value),
    }
  })
}
