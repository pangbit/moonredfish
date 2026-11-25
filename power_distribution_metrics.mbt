///|
/// Reported observations for one distribution unit, separate from its ratings.
pub struct PowerDistributionMetrics {
  resource : Resource
  power_watts : Field[SensorReading]
  energy_kwh : Field[SensorReading]
  power_load_percent : Field[SensorReading]
  temperature_celsius : Field[SensorReading]
  ambient_temperature_celsius : Field[SensorReading]
  humidity_percent : Field[SensorReading]
  absolute_humidity_g_per_m3 : Field[SensorReading]
}

///|
/// Decodes independent measurements without following their sensor sources.
pub fn Resource::power_distribution_metrics(
  self : Resource,
) -> PowerDistributionMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    power_watts: read_field(json, "PowerWatts", parse_sensorreading),
    energy_kwh: read_field(json, "EnergykWh", parse_sensorreading),
    power_load_percent: read_field(json, "PowerLoadPercent", parse_sensorreading),
    temperature_celsius: read_field(json, "TemperatureCelsius", parse_sensorreading),
    ambient_temperature_celsius: read_field(json, "AmbientTemperatureCelsius", parse_sensorreading),
    humidity_percent: read_field(json, "HumidityPercent", parse_sensorreading),
    absolute_humidity_g_per_m3: read_field(json, "AbsoluteHumidity", parse_sensorreading),
  }
}

///|
/// Reads measured apparent VA when separately reported, never a unit's capacity.
pub fn PowerDistributionMetrics::apparent_power_va(
  self : PowerDistributionMetrics,
) -> Field[Double] raise RedfishError {
  nested_field(self.resource.json, "PowerWatts", "ApparentVA", number_value)
}

///|
/// Reads the independently reported lifetime energy accumulator.
pub fn PowerDistributionMetrics::lifetime_energy_kwh(
  self : PowerDistributionMetrics,
) -> Field[Double] raise RedfishError {
  nested_field(self.resource.json, "EnergykWh", "LifetimeReading", number_value)
}

///|
/// Reads a distribution metrics resource at its known URI.
pub async fn Client::get_power_distribution_metrics(
  self : Client,
  path : String,
) -> PowerDistributionMetrics {
  self.get(path).power_distribution_metrics()
}

///|
/// Reads only the metrics explicitly advertised by this distribution unit.
pub async fn PowerDistribution::metrics(
  self : PowerDistribution,
  client : Client,
) -> Field[PowerDistributionMetrics] {
  client.linked_inventory_singleton(self.resource, "Metrics", Resource::power_distribution_metrics)
}
