///|
/// Nominal voltage in volts and physical context declared for one output rail.
pub struct PowerSupplyOutputRail {
  nominal_voltage : Field[Double]
  physical_context : Field[String]
}

///|
/// Reads a standalone supply's saved output rails in their declared order.
pub fn PowerSupply::output_rails(
  self : PowerSupply,
) -> Field[Array[Field[PowerSupplyOutputRail]]] raise RedfishError {
  guard self.resource is Some(_) else { return Missing }
  read_nullable_items(self.json, "OutputRails", row => {
    nominal_voltage: read_field(row, "NominalVoltage", number_value),
    physical_context: read_field(row, "PhysicalContext", string_value),
  })
}

///|
/// Keep a null rail excerpt at its wire index in the existing SensorReading array.
fn parse_rail_excerpt(value : Json) -> SensorReading raise RedfishError {
  match value {
    Null => { json: value, reading: Null }
    _ => parse_sensorreading(value)
  }
}

///|
/// Reported measurements for one modern power supply, not its nameplate capacity.
pub struct PowerSupplyMetrics {
  resource : Resource
  energy_kwh : Field[SensorReading]
  fan_speed_percent : Field[SensorReading]
  fan_speeds_percent : Field[Array[SensorReading]]
  fan_speeds_count : Field[Int32]
  frequency_hz : Field[SensorReading]
  input_current_amps : Field[SensorReading]
  input_power_watts : Field[SensorReading]
  input_voltage_volts : Field[SensorReading]
  output_power_watts : Field[SensorReading]
  rail_current_amps : Field[Array[SensorReading]]
  rail_current_count : Field[Int32]
  rail_power_watts : Field[Array[SensorReading]]
  rail_power_count : Field[Int32]
  rail_voltage_volts : Field[Array[SensorReading]]
  rail_voltage_count : Field[Int32]
  temperature_celsius : Field[SensorReading]
  status : Field[Health]
}

///|
/// Input current in amperes by conductor at one power supply.
pub struct PolyphaseCurrentReadings {
  line1 : Field[SensorReading]
  line2 : Field[SensorReading]
  line3 : Field[SensorReading]
  neutral : Field[SensorReading]
}

///|
pub fn PowerSupplyMetrics::polyphase_current_amps(
  self : PowerSupplyMetrics,
) -> Field[PolyphaseCurrentReadings] raise RedfishError {
  read_field(self.resource.json, "PolyPhaseCurrentAmps", phases => {
    line1: read_field(phases, "Line1", parse_sensorreading),
    line2: read_field(phases, "Line2", parse_sensorreading),
    line3: read_field(phases, "Line3", parse_sensorreading),
    neutral: read_field(phases, "Neutral", parse_sensorreading),
  })
}

///|
/// Input voltage in volts by the reported conductor pair at one power supply.
pub struct PolyphaseVoltageReadings {
  line1_to_line2 : Field[SensorReading]
  line1_to_neutral : Field[SensorReading]
  line2_to_line3 : Field[SensorReading]
  line2_to_neutral : Field[SensorReading]
  line3_to_line1 : Field[SensorReading]
  line3_to_neutral : Field[SensorReading]
}

///|
pub fn PowerSupplyMetrics::polyphase_voltage_volts(
  self : PowerSupplyMetrics,
) -> Field[PolyphaseVoltageReadings] raise RedfishError {
  read_field(self.resource.json, "PolyPhaseVoltage", phases => {
    line1_to_line2: read_field(phases, "Line1ToLine2", parse_sensorreading),
    line1_to_neutral: read_field(phases, "Line1ToNeutral", parse_sensorreading),
    line2_to_line3: read_field(phases, "Line2ToLine3", parse_sensorreading),
    line2_to_neutral: read_field(phases, "Line2ToNeutral", parse_sensorreading),
    line3_to_line1: read_field(phases, "Line3ToLine1", parse_sensorreading),
    line3_to_neutral: read_field(phases, "Line3ToNeutral", parse_sensorreading),
  })
}

///|
/// Named conductor pairs in a power supply's input power or energy report.
pub struct PolyphasePairReadings {
  line1_to_line2 : Field[SensorReading]
  line1_to_neutral : Field[SensorReading]
  line2_to_line3 : Field[SensorReading]
  line2_to_neutral : Field[SensorReading]
  line3_to_line1 : Field[SensorReading]
  line3_to_neutral : Field[SensorReading]
}

///|
fn parse_polyphase_pairs(phases : Json) -> PolyphasePairReadings raise RedfishError {
  let pairs = parse_supply_phase_excerpts(phases, parse_sensorreading)
  {
    line1_to_line2: pairs.line1_to_line2,
    line1_to_neutral: pairs.line1_to_neutral,
    line2_to_line3: pairs.line2_to_line3,
    line2_to_neutral: pairs.line2_to_neutral,
    line3_to_line1: pairs.line3_to_line1,
    line3_to_neutral: pairs.line3_to_neutral,
  }
}

///|
/// Reported input power in watts for each conductor pair.
pub fn PowerSupplyMetrics::polyphase_power_watts(
  self : PowerSupplyMetrics,
) -> Field[PolyphasePairReadings] raise RedfishError {
  read_field(self.resource.json, "PolyPhasePowerWatts", parse_polyphase_pairs)
}

///|
/// Reported input energy consumption in kilowatt-hours for each conductor pair.
pub fn PowerSupplyMetrics::polyphase_energy_kwh(
  self : PowerSupplyMetrics,
) -> Field[PolyphasePairReadings] raise RedfishError {
  read_field(self.resource.json, "PolyPhaseEnergykWh", parse_polyphase_pairs)
}

///|
/// A power reading in watts and the separately reported apparent power in VA.
pub struct PowerSupplyPowerExcerpt {
  sensor : SensorReading
  apparent_va : Field[Double]
}

///|
/// An energy reading in kWh and the sensor's lifetime accumulation in kWh.
pub struct PowerSupplyEnergyExcerpt {
  sensor : SensorReading
  lifetime_kwh : Field[Double]
}

///|
/// Input measurements keyed by the two conductors named in the metrics record.
pub struct PolyphaseExcerpts[T] {
  line1_to_line2 : Field[T]
  line1_to_neutral : Field[T]
  line2_to_line3 : Field[T]
  line2_to_neutral : Field[T]
  line3_to_line1 : Field[T]
  line3_to_neutral : Field[T]
}

///|
fn parse_supply_power_excerpt(json : Json) -> PowerSupplyPowerExcerpt raise RedfishError {
  { sensor: parse_sensorreading(json), apparent_va: read_field(json, "ApparentVA", number_value) }
}

///|
fn parse_supply_energy_excerpt(json : Json) -> PowerSupplyEnergyExcerpt raise RedfishError {
  { sensor: parse_sensorreading(json), lifetime_kwh: read_field(json, "LifetimeReading", number_value) }
}

///|
fn[T] parse_supply_phase_excerpts(
  phases : Json,
  decode : (Json) -> T raise RedfishError,
) -> PolyphaseExcerpts[T] raise RedfishError {
  {
    line1_to_line2: read_field(phases, "Line1ToLine2", decode),
    line1_to_neutral: read_field(phases, "Line1ToNeutral", decode),
    line2_to_line3: read_field(phases, "Line2ToLine3", decode),
    line2_to_neutral: read_field(phases, "Line2ToNeutral", decode),
    line3_to_line1: read_field(phases, "Line3ToLine1", decode),
    line3_to_neutral: read_field(phases, "Line3ToNeutral", decode),
  }
}

///|
pub fn PowerSupplyMetrics::input_power_excerpt(
  self : PowerSupplyMetrics,
) -> Field[PowerSupplyPowerExcerpt] raise RedfishError {
  read_field(self.resource.json, "InputPowerWatts", parse_supply_power_excerpt)
}

///|
pub fn PowerSupplyMetrics::output_power_excerpt(
  self : PowerSupplyMetrics,
) -> Field[PowerSupplyPowerExcerpt] raise RedfishError {
  read_field(self.resource.json, "OutputPowerWatts", parse_supply_power_excerpt)
}

///|
pub fn PowerSupplyMetrics::output_rail_power_excerpts(
  self : PowerSupplyMetrics,
) -> Field[Array[Field[PowerSupplyPowerExcerpt]]] raise RedfishError {
  read_nullable_items(self.resource.json, "RailPowerWatts", parse_supply_power_excerpt)
}

///|
pub fn PowerSupplyMetrics::total_energy_excerpt(
  self : PowerSupplyMetrics,
) -> Field[PowerSupplyEnergyExcerpt] raise RedfishError {
  read_field(self.resource.json, "EnergykWh", parse_supply_energy_excerpt)
}

///|
pub fn PowerSupplyMetrics::input_phase_power_excerpts(
  self : PowerSupplyMetrics,
) -> Field[PolyphaseExcerpts[PowerSupplyPowerExcerpt]] raise RedfishError {
  read_field(self.resource.json, "PolyPhasePowerWatts", phases =>
    parse_supply_phase_excerpts(phases, parse_supply_power_excerpt),
  )
}

///|
pub fn PowerSupplyMetrics::input_phase_energy_excerpts(
  self : PowerSupplyMetrics,
) -> Field[PolyphaseExcerpts[PowerSupplyEnergyExcerpt]] raise RedfishError {
  read_field(self.resource.json, "PolyPhaseEnergykWh", phases =>
    parse_supply_phase_excerpts(phases, parse_supply_energy_excerpt),
  )
}

///|
/// Reads the saved measurements for this supply.
pub fn Resource::power_supply_metrics(
  self : Resource,
) -> PowerSupplyMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    energy_kwh: read_field(json, "EnergykWh", parse_sensorreading),
    fan_speed_percent: read_field(json, "FanSpeedPercent", parse_sensorreading),
    fan_speeds_percent: read_array(
      json, "FanSpeedsPercent", parse_sensorreading,
    ),
    fan_speeds_count: read_field(
      json, "FanSpeedsPercent@odata.count", count_value,
    ),
    frequency_hz: read_field(json, "FrequencyHz", parse_sensorreading),
    input_current_amps: read_field(
      json, "InputCurrentAmps", parse_sensorreading,
    ),
    input_power_watts: read_field(json, "InputPowerWatts", parse_sensorreading),
    input_voltage_volts: read_field(json, "InputVoltage", parse_sensorreading),
    output_power_watts: read_field(
      json, "OutputPowerWatts", parse_sensorreading,
    ),
    rail_current_amps: read_array(json, "RailCurrentAmps", parse_rail_excerpt),
    rail_current_count: read_field(
      json, "RailCurrentAmps@odata.count", count_value,
    ),
    rail_power_watts: read_array(json, "RailPowerWatts", parse_rail_excerpt),
    rail_power_count: read_field(
      json, "RailPowerWatts@odata.count", count_value,
    ),
    rail_voltage_volts: read_array(json, "RailVoltage", parse_rail_excerpt),
    rail_voltage_count: read_field(json, "RailVoltage@odata.count", count_value),
    temperature_celsius: read_field(
      json, "TemperatureCelsius", parse_sensorreading,
    ),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a PowerSupplyMetrics resource at its given URI.
pub async fn Client::get_power_supply_metrics(
  self : Client,
  path : String,
) -> PowerSupplyMetrics {
  self.get(path).power_supply_metrics()
}

///|
/// Reads the modern supply's advertised Metrics resource. Legacy embedded supplies
/// have no independent resource and yield Missing without a read.
pub async fn PowerSupply::metrics(
  self : PowerSupply,
  client : Client,
) -> Field[PowerSupplyMetrics] {
  match self.resource {
    None => Missing
    Some(supply) =>
      client.linked_inventory_singleton(
        supply,
        "Metrics",
        Resource::power_supply_metrics,
      )
  }
}
