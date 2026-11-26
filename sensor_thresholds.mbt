///|
/// A saved threshold entry. Reading and hysteresis_reading use the sensor's reading units.
pub struct SensorThreshold {
  reading : Field[Double]
  activation : Field[String]
  dwell_time : Field[String]
  hysteresis_duration : Field[String]
  hysteresis_reading : Field[Double]
}

///|
/// Standard and user-defined thresholds independently reported by a sensor.
pub struct SensorThresholds {
  lower_caution : Field[SensorThreshold]
  lower_caution_user : Field[SensorThreshold]
  lower_critical : Field[SensorThreshold]
  lower_critical_user : Field[SensorThreshold]
  lower_fatal : Field[SensorThreshold]
  upper_caution : Field[SensorThreshold]
  upper_caution_user : Field[SensorThreshold]
  upper_critical : Field[SensorThreshold]
  upper_critical_user : Field[SensorThreshold]
  upper_fatal : Field[SensorThreshold]
}

///|
fn parse_sensor_threshold(value : Json) -> SensorThreshold raise RedfishError {
  {
    reading: read_field(value, "Reading", number_value),
    activation: read_field(value, "Activation", string_value),
    dwell_time: read_field(value, "DwellTime", string_value),
    hysteresis_duration: read_field(value, "HysteresisDuration", string_value),
    hysteresis_reading: read_field(value, "HysteresisReading", number_value),
  }
}

///|
/// Reads the selected sensor's saved threshold entries.
pub fn Sensor::thresholds(self : Sensor) -> Field[SensorThresholds] raise RedfishError {
  read_field(self.resource.json, "Thresholds", entries => {
    lower_caution: read_field(entries, "LowerCaution", parse_sensor_threshold),
    lower_caution_user: read_field(entries, "LowerCautionUser", parse_sensor_threshold),
    lower_critical: read_field(entries, "LowerCritical", parse_sensor_threshold),
    lower_critical_user: read_field(entries, "LowerCriticalUser", parse_sensor_threshold),
    lower_fatal: read_field(entries, "LowerFatal", parse_sensor_threshold),
    upper_caution: read_field(entries, "UpperCaution", parse_sensor_threshold),
    upper_caution_user: read_field(entries, "UpperCautionUser", parse_sensor_threshold),
    upper_critical: read_field(entries, "UpperCritical", parse_sensor_threshold),
    upper_critical_user: read_field(entries, "UpperCriticalUser", parse_sensor_threshold),
    upper_fatal: read_field(entries, "UpperFatal", parse_sensor_threshold),
  })
}
