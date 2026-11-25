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
/// Polyphase readings remain raw; this reader does not add phases or fetch sources.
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
