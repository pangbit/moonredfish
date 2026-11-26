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
async test "SEL generators and origins stay with each sensor-zero log entry" {
  let log = "/redfish/v1/Chassis/rack/LogServices/SEL"
  let path = log + "/Entries"
  let first = path + "/17"
  let second = path + "/3"
  let outlet = "/redfish/v1/Chassis/rack/Sensors/outlet"
  let inlet = "/redfish/v1/Chassis/rack/Sensors/inlet"
  let link = (uri : String) => ({ "@odata.id": Json::string(uri) } : Json)
  let record = (generator : String, origin : String) => {
    (
      {
        "EntryType": "SEL",
        "SensorNumber": 0,
        "SensorType": "Temperature",
        "GeneratorId": Json::string(generator),
        "Links": { "OriginOfCondition": link(origin) },
      } : Json)
  }
  let client = @moonredfish.Client::from_inventory(
    Map([
      (log, { "Entries": link(path) }),
      (path, { "Members": [link(first), link(second)] }),
      (first, record("0X002a", outlet)),
      (second, record("0x00B4", inlet)),
    ]),
  )
  let result = client.get(log).log_service().entries(client)
  assert_true(result.failures.is_empty())
  guard result.items is Value([a, b]) else {
    fail("expected two distinct log entries")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_true(a.sensor_number() is Value(0L) && b.sensor_number() is Value(0L))
  assert_true(
    a.generator_id() is Value("0X002a") && b.generator_id() is Value("0x00B4"),
  )
  assert_eq(
    [a.origin_of_condition().uri.value(), b.origin_of_condition().uri.value()],
    [Some(outlet), Some(inlet)],
  )
}

///|
test "SEL generator presence is independent of the declared origin" {
  let path = "/redfish/v1/Chassis/rack/LogServices/SEL/Entries/4"
  let origin = "/redfish/v1/Chassis/rack/Sensors/inlet"
  let origin_only = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "SensorNumber": 0,
    "Links": { "OriginOfCondition": { "@odata.id": Json::string(origin) } },
  }).log_entry()
  assert_true(origin_only.generator_id() is Missing)
  assert_eq(origin_only.origin_of_condition().uri.value(), Some(origin))
  let generator_only = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "SensorNumber": 0,
    "GeneratorId": "0x0000",
  }).log_entry()
  assert_true(
    generator_only.generator_id() is Value("0x0000") &&
    generator_only.origin_of_condition().uri is Missing,
  )
  let explicit_null = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "GeneratorId": null,
  }).log_entry()
  assert_true(explicit_null.generator_id() is Null)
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
