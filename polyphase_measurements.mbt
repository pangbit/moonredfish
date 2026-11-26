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
