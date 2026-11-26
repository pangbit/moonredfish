///|
/// Reported current in amperes for each named conductor.
pub struct PolyphaseCurrentReadings {
  line1 : Field[SensorReading]
  line2 : Field[SensorReading]
  line3 : Field[SensorReading]
  neutral : Field[SensorReading]
}

///|
fn read_polyphase_current_amps(
  json : Json,
) -> Field[PolyphaseCurrentReadings] raise RedfishError {
  read_field(json, "PolyPhaseCurrentAmps", phases => {
    line1: read_field(phases, "Line1", parse_sensorreading),
    line2: read_field(phases, "Line2", parse_sensorreading),
    line3: read_field(phases, "Line3", parse_sensorreading),
    neutral: read_field(phases, "Neutral", parse_sensorreading),
  })
}

///|
/// Reported voltage in volts for each named pair of conductors.
pub struct PolyphaseVoltageReadings {
  line1_to_line2 : Field[SensorReading]
  line1_to_neutral : Field[SensorReading]
  line2_to_line3 : Field[SensorReading]
  line2_to_neutral : Field[SensorReading]
  line3_to_line1 : Field[SensorReading]
  line3_to_neutral : Field[SensorReading]
}

///|
fn read_polyphase_voltage_volts(
  json : Json,
) -> Field[PolyphaseVoltageReadings] raise RedfishError {
  read_field(json, "PolyPhaseVoltage", phases => {
    line1_to_line2: read_field(phases, "Line1ToLine2", parse_sensorreading),
    line1_to_neutral: read_field(phases, "Line1ToNeutral", parse_sensorreading),
    line2_to_line3: read_field(phases, "Line2ToLine3", parse_sensorreading),
    line2_to_neutral: read_field(phases, "Line2ToNeutral", parse_sensorreading),
    line3_to_line1: read_field(phases, "Line3ToLine1", parse_sensorreading),
    line3_to_neutral: read_field(phases, "Line3ToNeutral", parse_sensorreading),
  })
}

///|
/// A power reading in watts and the separately reported apparent power in VA.
pub struct SensorPowerExcerpt {
  sensor : SensorReading
  apparent_va : Field[Double]
}

///|
/// An energy reading in kWh and the sensor's lifetime accumulation in kWh.
pub struct SensorEnergykWhExcerpt {
  sensor : SensorReading
  lifetime_kwh : Field[Double]
}

///|
/// Measurements keyed by the conductor pair declared by the resource.
pub struct PolyphaseExcerpts[T] {
  line1_to_line2 : Field[T]
  line1_to_neutral : Field[T]
  line2_to_line3 : Field[T]
  line2_to_neutral : Field[T]
  line3_to_line1 : Field[T]
  line3_to_neutral : Field[T]
}

///|
fn parse_power_sensor_excerpt(json : Json) -> SensorPowerExcerpt raise RedfishError {
  { sensor: parse_sensorreading(json), apparent_va: read_field(json, "ApparentVA", number_value) }
}

///|
fn parse_energy_sensor_excerpt(json : Json) -> SensorEnergykWhExcerpt raise RedfishError {
  { sensor: parse_sensorreading(json), lifetime_kwh: read_field(json, "LifetimeReading", number_value) }
}

///|
fn[T] parse_phase_excerpts(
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
fn read_phase_power_watts(
  json : Json,
) -> Field[PolyphaseExcerpts[SensorPowerExcerpt]] raise RedfishError {
  read_field(json, "PolyPhasePowerWatts", phases => parse_phase_excerpts(phases, parse_power_sensor_excerpt))
}

///|
fn read_phase_energy_kwh(
  json : Json,
) -> Field[PolyphaseExcerpts[SensorEnergykWhExcerpt]] raise RedfishError {
  read_field(json, "PolyPhaseEnergykWh", phases => parse_phase_excerpts(phases, parse_energy_sensor_excerpt))
}
