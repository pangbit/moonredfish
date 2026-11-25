///|
/// Flags reported by the NVMe health log; absent is distinct from false.
pub struct NvmeSmartCriticalWarnings {
  media_read_only : Field[Bool]
  subsystem_degraded : Field[Bool]
  pmr_unreliable : Field[Bool]
  power_backup_failed : Field[Bool]
  spare_capacity_worn_out : Field[Bool]
}

///|
/// Flags reported for the endurance group, separate from device-wide warnings.
pub struct NvmeEnduranceGroupWarnings {
  namespaces_read_only : Field[Bool]
  reliability_degraded : Field[Bool]
  spare_capacity_under_threshold : Field[Bool]
}

///|
/// Measurements reported by the NVMe SMART/health information log.
pub struct NvmeSmartMetrics {
  available_spare_percent : Field[Double]
  available_spare_threshold_percent : Field[Double]
  percentage_used : Field[Double]
  composite_temperature_celsius : Field[Double]
  power_on_hours : Field[Double]
  controller_busy_time_minutes : Field[Int64]
  critical_composite_temperature_minutes : Field[Int64]
  warning_composite_temperature_minutes : Field[Int64]
  data_units_read : Field[Int64]
  data_units_written : Field[Int64]
  host_read_commands : Field[Int64]
  host_write_commands : Field[Int64]
  media_and_data_integrity_errors : Field[Int64]
  error_information_log_entries : Field[Int64]
  power_cycles : Field[Int64]
  thermal_management_temp1_time_seconds : Field[Int64]
  thermal_management_temp1_transitions : Field[Int64]
  thermal_management_temp2_time_seconds : Field[Int64]
  thermal_management_temp2_transitions : Field[Int64]
  unsafe_shutdowns : Field[Int64]
  temperature_sensors_celsius : Field[Array[Field[Double]]]
  critical_warnings : Field[NvmeSmartCriticalWarnings]
  endurance_group_warnings : Field[NvmeEnduranceGroupWarnings]
}

///|
fn parse_nvme_critical_warnings(
  json : Json,
) -> NvmeSmartCriticalWarnings raise RedfishError {
  {
    media_read_only: read_field(json, "MediaInReadOnly", bool_value),
    subsystem_degraded: read_field(json, "OverallSubsystemDegraded", bool_value),
    pmr_unreliable: read_field(json, "PMRUnreliable", bool_value),
    power_backup_failed: read_field(json, "PowerBackupFailed", bool_value),
    spare_capacity_worn_out: read_field(
      json, "SpareCapacityWornOut", bool_value,
    ),
  }
}

///|
fn parse_nvme_endurance_warnings(
  json : Json,
) -> NvmeEnduranceGroupWarnings raise RedfishError {
  {
    namespaces_read_only: read_field(
      json, "NamespacesInReadOnlyMode", bool_value,
    ),
    reliability_degraded: read_field(json, "ReliabilityDegraded", bool_value),
    spare_capacity_under_threshold: read_field(
      json, "SpareCapacityUnderThreshold", bool_value,
    ),
  }
}

///|
fn parse_optional_temperature(value : Json) -> Field[Double] raise RedfishError {
  if value is Null {
    Null
  } else {
    Value(number_value(value))
  }
}

///|
fn parse_nvme_smart_metrics(json : Json) -> NvmeSmartMetrics raise RedfishError {
  {
    available_spare_percent: read_field(
      json, "AvailableSparePercent", number_value,
    ),
    available_spare_threshold_percent: read_field(
      json, "AvailableSpareThresholdPercent", number_value,
    ),
    percentage_used: read_field(json, "PercentageUsed", number_value),
    composite_temperature_celsius: read_field(
      json, "CompositeTemperatureCelsius", number_value,
    ),
    power_on_hours: read_field(json, "PowerOnHours", number_value),
    controller_busy_time_minutes: read_field(
      json, "ControllerBusyTimeMinutes", model_integer,
    ),
    critical_composite_temperature_minutes: read_field(
      json, "CriticalCompositeTempTimeMinutes", model_integer,
    ),
    warning_composite_temperature_minutes: read_field(
      json, "WarningCompositeTempTimeMinutes", model_integer,
    ),
    data_units_read: read_field(json, "DataUnitsRead", model_integer),
    data_units_written: read_field(json, "DataUnitsWritten", model_integer),
    host_read_commands: read_field(json, "HostReadCommands", model_integer),
    host_write_commands: read_field(json, "HostWriteCommands", model_integer),
    media_and_data_integrity_errors: read_field(
      json, "MediaAndDataIntegrityErrors", model_integer,
    ),
    error_information_log_entries: read_field(
      json, "NumberOfErrorInformationLogEntries", model_integer,
    ),
    power_cycles: read_field(json, "PowerCycles", model_integer),
    thermal_management_temp1_time_seconds: read_field(
      json, "ThermalMgmtTemp1TotalTimeSeconds", model_integer,
    ),
    thermal_management_temp1_transitions: read_field(
      json, "ThermalMgmtTemp1TransitionCount", model_integer,
    ),
    thermal_management_temp2_time_seconds: read_field(
      json, "ThermalMgmtTemp2TotalTimeSeconds", model_integer,
    ),
    thermal_management_temp2_transitions: read_field(
      json, "ThermalMgmtTemp2TransitionCount", model_integer,
    ),
    unsafe_shutdowns: read_field(json, "UnsafeShutdowns", model_integer),
    temperature_sensors_celsius: read_array(
      json, "TemperatureSensorsCelsius", parse_optional_temperature,
    ),
    critical_warnings: read_field(
      json, "CriticalWarnings", parse_nvme_critical_warnings,
    ),
    endurance_group_warnings: read_field(
      json, "EGCriticalWarningSummary", parse_nvme_endurance_warnings,
    ),
  }
}

///|
/// Decodes the drive's embedded SMART metrics locally, without a request.
pub fn DriveMetrics::nvme_smart(
  self : DriveMetrics,
) -> Field[NvmeSmartMetrics] raise RedfishError {
  read_field(self.resource.json, "NVMeSMART", parse_nvme_smart_metrics)
}

///|
/// Decodes the controller's embedded SMART metrics locally, without a request.
pub fn StorageControllerMetrics::nvme_smart(
  self : StorageControllerMetrics,
) -> Field[NvmeSmartMetrics] raise RedfishError {
  read_field(self.resource.json, "NVMeSMART", parse_nvme_smart_metrics)
}
