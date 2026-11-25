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

///|
/// Manager memory observations in bytes, not host memory inventory.
pub struct ManagerMemoryStatistics {
  total_bytes : Field[Int64]
  available_bytes : Field[Int64]
  free_bytes : Field[Int64]
  used_bytes : Field[Int64]
  shared_bytes : Field[Int64]
  buffers_and_cache_bytes : Field[Int64]
}

///|
/// Reported manager memory ECC totals, not host DIMM errors.
pub struct ManagerMemoryECCStatistics {
  correctable_ecc_error_count : Field[Int64]
  uncorrectable_ecc_error_count : Field[Int64]
}

///|
/// Decodes reported memory bytes without deriving used or available memory.
pub fn ManagerDiagnosticData::memory_statistics(
  self : ManagerDiagnosticData,
) -> Field[ManagerMemoryStatistics] raise RedfishError {
  read_field(self.resource.json, "MemoryStatistics", value => {
    {
      total_bytes: read_field(value, "TotalBytes", model_integer),
      available_bytes: read_field(value, "AvailableBytes", model_integer),
      free_bytes: read_field(value, "FreeBytes", model_integer),
      used_bytes: read_field(value, "UsedBytes", model_integer),
      shared_bytes: read_field(value, "SharedBytes", model_integer),
      buffers_and_cache_bytes: read_field(value, "BuffersAndCacheBytes", model_integer),
    }
  })
}

///|
/// Decodes manager ECC counts from the same already-fetched resource.
pub fn ManagerDiagnosticData::memory_ecc_statistics(
  self : ManagerDiagnosticData,
) -> Field[ManagerMemoryECCStatistics] raise RedfishError {
  read_field(self.resource.json, "MemoryECCStatistics", value => {
    {
      correctable_ecc_error_count: read_field(value, "CorrectableECCErrorCount", model_integer),
      uncorrectable_ecc_error_count: read_field(value, "UncorrectableECCErrorCount", model_integer),
    }
  })
}

///|
/// Reported CPU time shares of this manager, not host or per-process CPU usage.
pub struct ManagerProcessorStatistics {
  kernel_percent : Field[Double]
  user_percent : Field[Double]
}

///|
/// Reported counters for one manager I2C diagnostic entry.
pub struct ManagerI2CBusStatistics {
  name : Field[String]
  bus_error_count : Field[Int64]
  nack_count : Field[Int64]
  total_transaction_count : Field[Int64]
}

///|
/// Reads the manager's optional reported kernel and user CPU percentages.
pub fn ManagerDiagnosticData::processor_statistics(
  self : ManagerDiagnosticData,
) -> Field[ManagerProcessorStatistics] raise RedfishError {
  read_field(self.resource.json, "ProcessorStatistics", value => {
    {
      kernel_percent: read_field(value, "KernelPercent", number_value),
      user_percent: read_field(value, "UserPercent", number_value),
    }
  })
}

///|
/// Reads already reported bus entries in source order, without bus or network I/O.
pub fn ManagerDiagnosticData::i2c_buses(
  self : ManagerDiagnosticData,
) -> Field[Array[ManagerI2CBusStatistics]] raise RedfishError {
  read_array(self.resource.json, "I2CBuses", value => {
    {
      name: read_field(value, "I2CBusName", string_value),
      bus_error_count: read_field(value, "BusErrorCount", model_integer),
      nack_count: read_field(value, "NACKCount", model_integer),
      total_transaction_count: read_field(
        value, "TotalTransactionCount", model_integer,
      ),
    }
  })
}
