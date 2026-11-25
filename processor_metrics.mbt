///|
/// Selected reported per-processor measurements and counters.
pub struct ProcessorMetrics {
  resource : Resource
  operating_speed_mhz : Field[Int64]
  average_frequency_mhz : Field[Double]
  bandwidth_percent : Field[Double]
  frequency_ratio : Field[Double]
  kernel_percent : Field[Double]
  user_percent : Field[Double]
  consumed_power_watts : Field[Double]
  temperature_celsius : Field[Double]
  throttling_headroom_celsius : Field[Double]
  core_voltage_volts : Field[SensorReading]
  local_memory_bandwidth_bytes : Field[Int64]
  remote_memory_bandwidth_bytes : Field[Int64]
  correctable_core_error_count : Field[Int64]
  uncorrectable_core_error_count : Field[Int64]
  correctable_other_error_count : Field[Int64]
  uncorrectable_other_error_count : Field[Int64]
  power_limit_throttle_duration : Field[String]
  thermal_limit_throttle_duration : Field[String]
  lifetime_start_datetime : Field[String]
}

///|
/// Decodes selected aggregate readings without inferring values from each core.
pub fn Resource::processor_metrics(
  self : Resource,
) -> ProcessorMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    operating_speed_mhz: read_field(json, "OperatingSpeedMHz", model_integer),
    average_frequency_mhz: read_field(json, "AverageFrequencyMHz", number_value),
    bandwidth_percent: read_field(json, "BandwidthPercent", number_value),
    frequency_ratio: read_field(json, "FrequencyRatio", number_value),
    kernel_percent: read_field(json, "KernelPercent", number_value),
    user_percent: read_field(json, "UserPercent", number_value),
    consumed_power_watts: read_field(json, "ConsumedPowerWatt", number_value),
    temperature_celsius: read_field(json, "TemperatureCelsius", number_value),
    throttling_headroom_celsius: read_field(
      json, "ThrottlingCelsius", number_value,
    ),
    core_voltage_volts: read_field(json, "CoreVoltage", parse_sensorreading),
    local_memory_bandwidth_bytes: read_field(
      json, "LocalMemoryBandwidthBytes", model_integer,
    ),
    remote_memory_bandwidth_bytes: read_field(
      json, "RemoteMemoryBandwidthBytes", model_integer,
    ),
    correctable_core_error_count: read_field(
      json, "CorrectableCoreErrorCount", model_integer,
    ),
    uncorrectable_core_error_count: read_field(
      json, "UncorrectableCoreErrorCount", model_integer,
    ),
    correctable_other_error_count: read_field(
      json, "CorrectableOtherErrorCount", model_integer,
    ),
    uncorrectable_other_error_count: read_field(
      json, "UncorrectableOtherErrorCount", model_integer,
    ),
    power_limit_throttle_duration: read_field(
      json, "PowerLimitThrottleDuration", string_value,
    ),
    thermal_limit_throttle_duration: read_field(
      json, "ThermalLimitThrottleDuration", string_value,
    ),
    lifetime_start_datetime: read_field(
      json, "LifetimeStartDateTime", string_value,
    ),
  }
}

///|
/// Reads a known ProcessorMetrics resource URI.
pub async fn Client::get_processor_metrics(
  self : Client,
  path : String,
) -> ProcessorMetrics {
  self.get(path).processor_metrics()
}

///|
/// Reads only the metrics advertised by this processor.
pub async fn Processor::metrics(
  self : Processor,
  client : Client,
) -> Field[ProcessorMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::processor_metrics,
  )
}
