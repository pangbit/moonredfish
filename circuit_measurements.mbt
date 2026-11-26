///|
/// Reported circuit measurements, separate from nominal and rated values.
pub struct CircuitMeasurements {
  voltage_volts : Field[SensorReading]
  current_amps : Field[SensorReading]
  frequency_hz : Field[SensorReading]
  power_watts : Field[SensorReading]
  power_load_percent : Field[SensorReading]
  energy_kwh : Field[SensorReading]
}

///|
/// Reads only the measurements already present in the circuit response.
/// The scalar excerpts are independent of the named conductor readings.
pub fn Circuit::measurements(
  self : Circuit,
) -> CircuitMeasurements raise RedfishError {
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
/// Real power in watts and apparent power in VA reported for this circuit.
pub fn Circuit::total_power_excerpt(
  self : Circuit,
) -> Field[SensorPowerExcerpt] raise RedfishError {
  read_field(self.resource.json, "PowerWatts", parse_power_sensor_excerpt)
}

///|
/// Current-period and lifetime energy in kWh reported for this circuit.
pub fn Circuit::total_energy_excerpt(
  self : Circuit,
) -> Field[SensorEnergykWhExcerpt] raise RedfishError {
  read_field(self.resource.json, "EnergykWh", parse_energy_sensor_excerpt)
}

///|
/// The circuit's reported current imbalance between phases, in percent.
pub fn Circuit::unbalanced_current_percent(
  self : Circuit,
) -> Field[SensorReading] raise RedfishError {
  read_field(self.resource.json, "UnbalancedCurrentPercent", parse_sensorreading)
}

///|
/// The circuit's reported voltage imbalance between phases, in percent.
pub fn Circuit::unbalanced_voltage_percent(
  self : Circuit,
) -> Field[SensorReading] raise RedfishError {
  read_field(self.resource.json, "UnbalancedVoltagePercent", parse_sensorreading)
}

///|
/// Current by conductor reported by this circuit.
pub fn Circuit::polyphase_current_amps(
  self : Circuit,
) -> Field[PolyphaseCurrentReadings] raise RedfishError {
  read_polyphase_current_amps(self.resource.json)
}

///|
/// Voltage by conductor pair reported by this circuit.
pub fn Circuit::polyphase_voltage_volts(
  self : Circuit,
) -> Field[PolyphaseVoltageReadings] raise RedfishError {
  read_polyphase_voltage_volts(self.resource.json)
}

///|
/// Reported watts and optional apparent VA for each circuit conductor pair.
pub fn Circuit::polyphase_power_watts(
  self : Circuit,
) -> Field[PolyphaseExcerpts[SensorPowerExcerpt]] raise RedfishError {
  read_phase_power_watts(self.resource.json)
}

///|
/// Reported period and lifetime energy in kWh for each circuit conductor pair.
pub fn Circuit::polyphase_energy_kwh(
  self : Circuit,
) -> Field[PolyphaseExcerpts[SensorEnergykWhExcerpt]] raise RedfishError {
  read_phase_energy_kwh(self.resource.json)
}
