///|
/// Reported measurements for one heater, not the subsystem-wide totals.
pub struct HeaterMetrics {
  resource : Resource
  power_watts : Field[SensorReading]
  pre_power_on_seconds : Field[Int64]
  runtime_seconds : Field[Int64]
  temperature_readings_celsius : Field[Array[SensorReading]]
  temperature_readings_count : Field[Int32]
}

///|
/// Decodes local measurements without following sensor sources.
pub fn Resource::heater_metrics(
  self : Resource,
) -> HeaterMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    power_watts: read_field(json, "PowerWatts", parse_sensorreading),
    pre_power_on_seconds: read_field(
      json, "PrePowerOnHeatingTimeSeconds", model_integer,
    ),
    runtime_seconds: read_field(
      json, "RuntimeHeatingTimeSeconds", model_integer,
    ),
    temperature_readings_celsius: read_array(
      json, "TemperatureReadingsCelsius", parse_sensorreading,
    ),
    temperature_readings_count: read_field(
      json, "TemperatureReadingsCelsius@odata.count", count_value,
    ),
  }
}

///|
/// Reads a HeaterMetrics resource at its known URI.
pub async fn Client::get_heater_metrics(
  self : Client,
  path : String,
) -> HeaterMetrics {
  self.get(path).heater_metrics()
}

///|
/// Reads only the metrics resource explicitly advertised by this heater.
pub async fn Heater::metrics(
  self : Heater,
  client : Client,
) -> Field[HeaterMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::heater_metrics,
  )
}
