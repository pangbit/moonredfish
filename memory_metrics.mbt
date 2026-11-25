///|
/// Reported memory counters for a specified interval; no summation across modules.
pub struct MemoryMetricsCounters {
  blocks_read : Field[Int64]
  blocks_written : Field[Int64]
  correctable_ecc_error_count : Field[Int64]
  uncorrectable_ecc_error_count : Field[Int64]
  indeterminate_correctable_error_count : Field[Int64]
  indeterminate_uncorrectable_error_count : Field[Int64]
}

///|
/// Selected health observations reported by the memory metrics resource.
pub struct MemoryMetricsHealth {
  data_loss_detected : Field[Bool]
  last_shutdown_success : Field[Bool]
  performance_degraded : Field[Bool]
  predicted_media_life_left_percent : Field[Double]
  remaining_spare_block_percent : Field[Double]
}

///|
/// Selected per-module measurements. The reported operating speed can represent
/// MHz or MT/s, depending on the memory technology and service's reporting.
pub struct MemoryMetrics {
  resource : Resource
  bandwidth_percent : Field[Double]
  block_size_bytes : Field[Int64]
  capacity_utilization_percent : Field[Double]
  corrected_persistent_error_count : Field[Int64]
  corrected_volatile_error_count : Field[Int64]
  dirty_shutdown_count : Field[Int64]
  operating_speed_reported : Field[Int64]
  current_period : Field[MemoryMetricsCounters]
  lifetime : Field[MemoryMetricsCounters]
  lifetime_start_datetime : Field[String]
  health_data : Field[MemoryMetricsHealth]
}

///|
fn parse_memory_metrics_counters(
  json : Json,
) -> MemoryMetricsCounters raise RedfishError {
  {
    blocks_read: read_field(json, "BlocksRead", model_integer),
    blocks_written: read_field(json, "BlocksWritten", model_integer),
    correctable_ecc_error_count: read_field(
      json, "CorrectableECCErrorCount", model_integer,
    ),
    uncorrectable_ecc_error_count: read_field(
      json, "UncorrectableECCErrorCount", model_integer,
    ),
    indeterminate_correctable_error_count: read_field(
      json, "IndeterminateCorrectableErrorCount", model_integer,
    ),
    indeterminate_uncorrectable_error_count: read_field(
      json, "IndeterminateUncorrectableErrorCount", model_integer,
    ),
  }
}

///|
fn parse_memory_metrics_health(
  json : Json,
) -> MemoryMetricsHealth raise RedfishError {
  {
    data_loss_detected: read_field(json, "DataLossDetected", bool_value),
    last_shutdown_success: read_field(json, "LastShutdownSuccess", bool_value),
    performance_degraded: read_field(json, "PerformanceDegraded", bool_value),
    predicted_media_life_left_percent: read_field(
      json, "PredictedMediaLifeLeftPercent", number_value,
    ),
    remaining_spare_block_percent: read_field(
      json, "RemainingSpareBlockPercentage", number_value,
    ),
  }
}

///|
/// Decodes reported counters without combining periods or clearing them.
pub fn Resource::memory_metrics(
  self : Resource,
) -> MemoryMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    bandwidth_percent: read_field(json, "BandwidthPercent", number_value),
    block_size_bytes: read_field(json, "BlockSizeBytes", model_integer),
    capacity_utilization_percent: read_field(
      json, "CapacityUtilizationPercent", number_value,
    ),
    corrected_persistent_error_count: read_field(
      json, "CorrectedPersistentErrorCount", model_integer,
    ),
    corrected_volatile_error_count: read_field(
      json, "CorrectedVolatileErrorCount", model_integer,
    ),
    dirty_shutdown_count: read_field(json, "DirtyShutdownCount", model_integer),
    operating_speed_reported: read_field(
      json, "OperatingSpeedMHz", model_integer,
    ),
    current_period: read_field(
      json, "CurrentPeriod", parse_memory_metrics_counters,
    ),
    lifetime: read_field(json, "LifeTime", parse_memory_metrics_counters),
    lifetime_start_datetime: read_field(
      json, "LifetimeStartDateTime", string_value,
    ),
    health_data: read_field(json, "HealthData", parse_memory_metrics_health),
  }
}

///|
/// Reads a known MemoryMetrics resource URI.
pub async fn Client::get_memory_metrics(
  self : Client,
  path : String,
) -> MemoryMetrics {
  self.get(path).memory_metrics()
}

///|
/// Reads the metrics resource advertised by this memory module.
pub async fn Memory::metrics(
  self : Memory,
  client : Client,
) -> Field[MemoryMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::memory_metrics,
  )
}
