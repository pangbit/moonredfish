///|
/// One declared input range on an embedded Power.PowerSupplies member.
pub struct LegacyPowerInputRange {
  input_type : Field[String]
  minimum_voltage : Field[Double]
  maximum_voltage : Field[Double]
  minimum_frequency_hz : Field[Double]
  maximum_frequency_hz : Field[Double]
  output_wattage : Field[Double]
}

///|
/// One declared input range on a standalone PowerSupply resource.
pub struct ModernPowerInputRange {
  nominal_voltage_type : Field[String]
  capacity_watts : Field[Double]
}

///|
/// Reads the embedded member's declared ranges in order.
pub fn PowerSupply::legacy_input_ranges(
  self : PowerSupply,
) -> Field[Array[Field[LegacyPowerInputRange]]] raise RedfishError {
  guard self.resource is None else { return Missing }
  read_nullable_items(self.json, "InputRanges", row => {
    input_type: read_field(row, "InputType", string_value),
    minimum_voltage: read_field(row, "MinimumVoltage", number_value),
    maximum_voltage: read_field(row, "MaximumVoltage", number_value),
    minimum_frequency_hz: read_field(row, "MinimumFrequencyHz", number_value),
    maximum_frequency_hz: read_field(row, "MaximumFrequencyHz", number_value),
    output_wattage: read_field(row, "OutputWattage", number_value),
  })
}

///|
/// Reads the standalone supply's declared ranges in order.
pub fn PowerSupply::modern_input_ranges(
  self : PowerSupply,
) -> Field[Array[Field[ModernPowerInputRange]]] raise RedfishError {
  guard self.resource is Some(_) else { return Missing }
  read_nullable_items(self.json, "InputRanges", row => {
    nominal_voltage_type: read_field(row, "NominalVoltageType", string_value),
    capacity_watts: read_field(row, "CapacityWatts", number_value),
  })
}
