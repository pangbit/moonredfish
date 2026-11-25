///|
/// Whole-chassis environment readings as reported, not combined with subsystem metrics.
pub struct EnvironmentMetrics {
  resource : Resource
  absolute_humidity_g_per_m3 : Field[SensorReading]
  ambient_temperature_celsius : Field[SensorReading]
  current_amps : Field[SensorReading]
  dew_point_celsius : Field[SensorReading]
  energy_joules : Field[SensorReading]
  energy_kwh : Field[SensorReading]
  fan_speeds_percent : Field[Array[SensorReading]]
  fan_speeds_count : Field[Int32]
  humidity_percent : Field[SensorReading]
  power_load_percent : Field[SensorReading]
  power_watts : Field[SensorReading]
  temperature_celsius : Field[SensorReading]
  voltage_volts : Field[SensorReading]
}

///|
/// Decodes measurement excerpts; PowerLimitWatts remains raw, non-executable metadata.
pub fn Resource::environment_metrics(
  self : Resource,
) -> EnvironmentMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    absolute_humidity_g_per_m3: read_field(
      json, "AbsoluteHumidity", parse_sensorreading,
    ),
    ambient_temperature_celsius: read_field(
      json, "AmbientTemperatureCelsius", parse_sensorreading,
    ),
    current_amps: read_field(json, "CurrentAmps", parse_sensorreading),
    dew_point_celsius: read_field(json, "DewPointCelsius", parse_sensorreading),
    energy_joules: read_field(json, "EnergyJoules", parse_sensorreading),
    energy_kwh: read_field(json, "EnergykWh", parse_sensorreading),
    fan_speeds_percent: read_array(
      json, "FanSpeedsPercent", parse_sensorreading,
    ),
    fan_speeds_count: read_field(
      json, "FanSpeedsPercent@odata.count", count_value,
    ),
    humidity_percent: read_field(json, "HumidityPercent", parse_sensorreading),
    power_load_percent: read_field(
      json, "PowerLoadPercent", parse_sensorreading,
    ),
    power_watts: read_field(json, "PowerWatts", parse_sensorreading),
    temperature_celsius: read_field(
      json, "TemperatureCelsius", parse_sensorreading,
    ),
    voltage_volts: read_field(json, "Voltage", parse_sensorreading),
  }
}

///|
/// Reads an EnvironmentMetrics resource at its given URI.
pub async fn Client::get_environment_metrics(
  self : Client,
  path : String,
) -> EnvironmentMetrics {
  self.get(path).environment_metrics()
}

///|
/// Reads only the advertised Chassis.EnvironmentMetrics resource.
pub async fn Client::environment_metrics(
  self : Client,
  chassis : Resource,
) -> Field[EnvironmentMetrics] {
  self.linked_metric(
    chassis,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}
