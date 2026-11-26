///|
/// Electrical observations supplied by an outlet, not its rating or power state.
pub struct OutletMeasurements {
  voltage_volts : Field[SensorReading]
  current_amps : Field[SensorReading]
  frequency_hz : Field[SensorReading]
  power_watts : Field[SensorReading]
  power_load_percent : Field[SensorReading]
  energy_kwh : Field[SensorReading]
}

///|
/// Decodes scalar excerpts already in the outlet response.
/// The reader does not fetch sensor sources, combine phases or infer power state.
pub fn Outlet::measurements(
  self : Outlet,
) -> OutletMeasurements raise RedfishError {
  let json = self.resource.json
  {
    voltage_volts: read_field(json, "Voltage", parse_sensorreading),
    current_amps: read_field(json, "CurrentAmps", parse_sensorreading),
    frequency_hz: read_field(json, "FrequencyHz", parse_sensorreading),
    power_watts: read_field(json, "PowerWatts", parse_sensorreading),
    power_load_percent: read_field(json, "PowerLoadPercent", parse_sensorreading),
    energy_kwh: read_field(json, "EnergykWh", parse_sensorreading),
  }
}

///|
/// Real power in watts and apparent power in VA reported for this outlet.
pub fn Outlet::total_power_excerpt(
  self : Outlet,
) -> Field[SensorPowerExcerpt] raise RedfishError {
  read_field(self.resource.json, "PowerWatts", parse_power_sensor_excerpt)
}

///|
/// Current-period and lifetime energy in kWh reported for this outlet.
pub fn Outlet::total_energy_excerpt(
  self : Outlet,
) -> Field[SensorEnergykWhExcerpt] raise RedfishError {
  read_field(self.resource.json, "EnergykWh", parse_energy_sensor_excerpt)
}

///|
/// Reported current in amperes for each named outlet conductor.
pub fn Outlet::polyphase_current_amps(
  self : Outlet,
) -> Field[PolyphaseCurrentReadings] raise RedfishError {
  read_polyphase_current_amps(self.resource.json)
}

///|
/// Reported voltage in volts for each named outlet conductor pair.
pub fn Outlet::polyphase_voltage_volts(
  self : Outlet,
) -> Field[PolyphaseVoltageReadings] raise RedfishError {
  read_polyphase_voltage_volts(self.resource.json)
}
