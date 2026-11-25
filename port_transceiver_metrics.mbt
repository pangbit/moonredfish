///|
/// Reported transceiver totals, not values calculated from individual lanes.
pub struct PortTransceiverMetrics {
  rx_input_power_milliwatts : Field[Double]
  tx_output_power_milliwatts : Field[Double]
  tx_bias_current_milliamps : Field[Double]
  supply_voltage : Field[Double]
  wavelength_nanometers : Field[String]
  priv json : Json
}

///|
fn parse_port_transceiver_metrics(
  json : Json,
) -> PortTransceiverMetrics raise RedfishError {
  {
    json,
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

///|
/// Reported readings for one lane; identifiers are local to its transceiver.
pub struct PortTransceiverLaneMetrics {
  lane_id : Field[UInt64]
  rx_input_power_milliwatts : Field[Double]
  tx_output_power_milliwatts : Field[Double]
  tx_bias_current_milliamps : Field[Double]
}

///|
fn parse_port_transceiver_lane_metrics(
  json : Json,
) -> PortTransceiverLaneMetrics raise RedfishError {
  {
    lane_id: read_field(json, "LaneId", value => {
      if value is Number(number, repr=None) && number >= 9007199254740992.0 {
        raise InvalidResponse("large lane identifier requires the original JSON integer")
      }
      model_unsigned(value)
    }),
    rx_input_power_milliwatts: read_field(json, "RXInputPowerMilliWatts", number_value),
    tx_output_power_milliwatts: read_field(json, "TXOutputPowerMilliWatts", number_value),
    tx_bias_current_milliamps: read_field(json, "TXBiasCurrentMilliAmps", number_value),
  }
}

///|
/// Decodes lanes already reported for this transceiver, without another request.
pub fn PortTransceiverMetrics::by_lane(
  self : PortTransceiverMetrics,
) -> Field[Array[PortTransceiverLaneMetrics]] raise RedfishError {
  read_array(self.json, "ByLane", parse_port_transceiver_lane_metrics)
}
