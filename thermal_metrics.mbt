///|
/// The reported temperatures by position, in degrees Celsius.
pub struct TemperatureSummary {
  ambient : Field[SensorReading]
  exhaust : Field[SensorReading]
  intake : Field[SensorReading]
  internal : Field[SensorReading]
}

///|
/// Reported heater activity; values are seconds, not durations since startup.
pub struct HeaterSummary {
  pre_power_on_seconds : Field[Int64]
  runtime_seconds : Field[Int64]
}

///|
/// Reported thermal management metrics, separate from whole-chassis readings.
pub struct ThermalMetrics {
  resource : Resource
  temperature_summary_celsius : Field[TemperatureSummary]
  temperature_readings_celsius : Field[Array[SensorReading]]
  temperature_readings_count : Field[Int32]
  airflow_cubic_meters_per_minute : Field[SensorReading]
  delta_pressure_kpa : Field[SensorReading]
  power_watts : Field[SensorReading]
  energy_kwh : Field[SensorReading]
  heater_summary : Field[HeaterSummary]
}

///|
/// The declared URI of the source sensor, without fetching or rewriting it.
pub fn SensorReading::data_source_uri(
  self : SensorReading,
) -> Field[String] raise RedfishError {
  read_field(self.json, "DataSourceUri", string_value)
}

///|
fn parse_temperature_summary(
  value : Json,
) -> TemperatureSummary raise RedfishError {
  {
    ambient: read_field(value, "Ambient", parse_sensorreading),
    exhaust: read_field(value, "Exhaust", parse_sensorreading),
    intake: read_field(value, "Intake", parse_sensorreading),
    internal: read_field(value, "Internal", parse_sensorreading),
  }
}

///|
fn parse_heater_summary(value : Json) -> HeaterSummary raise RedfishError {
  {
    pre_power_on_seconds: read_field(
      value, "TotalPrePowerOnHeatingTimeSeconds", model_integer,
    ),
    runtime_seconds: read_field(
      value, "TotalRuntimeHeatingTimeSeconds", model_integer,
    ),
  }
}

///|
/// Decodes selected readings and keeps the original resource and excerpt JSON.
pub fn Resource::thermal_metrics(
  self : Resource,
) -> ThermalMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    temperature_summary_celsius: read_field(
      json, "TemperatureSummaryCelsius", parse_temperature_summary,
    ),
    temperature_readings_celsius: read_array(
      json, "TemperatureReadingsCelsius", parse_sensorreading,
    ),
    temperature_readings_count: read_field(
      json, "TemperatureReadingsCelsius@odata.count", count_value,
    ),
    airflow_cubic_meters_per_minute: read_field(
      json, "AirFlowCubicMetersPerMinute", parse_sensorreading,
    ),
    delta_pressure_kpa: read_field(
      json, "DeltaPressurekPa", parse_sensorreading,
    ),
    power_watts: read_field(json, "PowerWatts", parse_sensorreading),
    energy_kwh: read_field(json, "EnergykWh", parse_sensorreading),
    heater_summary: read_field(json, "HeaterSummary", parse_heater_summary),
  }
}

///|
/// Reads a ThermalMetrics resource at its given URI.
pub async fn Client::get_thermal_metrics(
  self : Client,
  path : String,
) -> ThermalMetrics {
  self.get(path).thermal_metrics()
}

///|
/// Reads only the advertised ThermalSubsystem.ThermalMetrics resource.
pub async fn Client::thermal_metrics(
  self : Client,
  subsystem : Resource,
) -> Field[ThermalMetrics] {
  self.linked_metric(subsystem, "ThermalMetrics", Resource::thermal_metrics)
}

///|
async fn[T] Client::linked_metric(
  self : Client,
  owner : Resource,
  key : String,
  decode : (Resource) -> T raise RedfishError,
) -> Field[T] {
  match read_field(owner.json, key, object_value) {
    Missing => Missing
    Null => Null
    Value(raw) => {
      // Require a validated Redfish URI, including when an inline resource is used.
      ignore(link_uri(raw))
      self.resolve_or_get(
        resolved_link_with_state(raw, owner.consumed_singletons, key),
        decode,
      )
    }
  }
}
