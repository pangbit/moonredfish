///|
/// Reported transceiver totals, not values calculated from individual lanes.
pub struct PortTransceiverMetrics {
  rx_input_power_milliwatts : Field[Double]
  tx_output_power_milliwatts : Field[Double]
  tx_bias_current_milliamps : Field[Double]
  supply_voltage : Field[Double]
  wavelength_nanometers : Field[String]
}

///|
fn parse_port_transceiver_metrics(
  json : Json,
) -> PortTransceiverMetrics raise RedfishError {
  {
    rx_input_power_milliwatts: read_field(json, "RXInputPowerMilliWatts", number_value),
    tx_output_power_milliwatts: read_field(json, "TXOutputPowerMilliWatts", number_value),
    tx_bias_current_milliamps: read_field(json, "TXBiasCurrentMilliAmps", number_value),
    supply_voltage: read_field(json, "SupplyVoltage", number_value),
    wavelength_nanometers: read_field(json, "WavelengthNanometers", string_value),
  }
}

///|
/// Reads reported transceiver entries in source order without fetching anything.
pub fn PortMetrics::transceivers(
  self : PortMetrics,
) -> Field[Array[PortTransceiverMetrics]] raise RedfishError {
  read_array(self.resource.json, "Transceivers", parse_port_transceiver_metrics)
}
