///|
test "SEL entries retain their own sensor number and type" {
  let path = "/redfish/v1/Chassis/rack/LogServices/SEL/Entries/"
  let fan = @moonredfish.parse_resource(path + "1", {
    "EntryType": "SEL",
    "MessageId": "Example.1.0.SensorObservation",
    "SensorNumber": 0,
    "SensorType": "Fan",
  }).log_entry()
  let power = @moonredfish.parse_resource(path + "2", {
    "EntryType": "SEL",
    "MessageId": "Example.1.0.SensorObservation",
    "SensorNumber": 37,
    "SensorType": "Power Supply / Converter",
  }).log_entry()
  assert_true(
    fan.sensor_number() is Value(0L) && fan.sensor_type() is Value("Fan"),
  )
  assert_true(
    power.sensor_number() is Value(37L) &&
    power.sensor_type() is Value("Power Supply / Converter"),
  )
}

///|
test "log sensor fields retain null and omission independently of the message ID" {
  let path = "/redfish/v1/Chassis/rack/LogServices/SEL/Entries/3"
  let omitted = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "MessageId": "Example.1.0.FanSpeed",
  }).log_entry()
  assert_true(
    omitted.sensor_number() is Missing && omitted.sensor_type() is Missing,
  )
  let type_only = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "SensorNumber": null,
    "SensorType": "Temperature",
  }).log_entry()
  assert_true(
    type_only.sensor_number() is Null &&
    type_only.sensor_type() is Value("Temperature"),
  )
  let number_only = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "SensorNumber": 0,
    "SensorType": null,
  }).log_entry()
  assert_true(
    number_only.sensor_number() is Value(0L) &&
    number_only.sensor_type() is Null,
  )
}
