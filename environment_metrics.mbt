///|
/// Reported environment readings for the resource owner, not combined with other metrics.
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
/// Decodes this resource's measurement excerpts.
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
/// Reported PowerLimitWatts.SetPoint in watts from this metrics record.
pub fn EnvironmentMetrics::power_limit_set_point_watts(
  self : EnvironmentMetrics,
) -> Field[Double] raise RedfishError {
  nested_field(self.resource.json, "PowerLimitWatts", "SetPoint", number_value)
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
  self.linked_inventory_singleton(
    chassis,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics separately advertised by this physical drive.
pub async fn Drive::environment_metrics(
  self : Drive,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics separately advertised by this memory module.
pub async fn Memory::environment_metrics(
  self : Memory,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics separately advertised by this processor.
pub async fn Processor::environment_metrics(
  self : Processor,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics separately advertised by this storage controller.
pub async fn StorageController::environment_metrics(
  self : StorageController,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics declared by this network adapter.
pub async fn NetworkAdapter::environment_metrics(
  self : NetworkAdapter,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics declared by this port or its attached SFP.
pub async fn Port::environment_metrics(
  self : Port,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads only the EnvironmentMetrics declared on this PCIe device.
pub async fn PCIeDevice::environment_metrics(
  self : PCIeDevice,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}
