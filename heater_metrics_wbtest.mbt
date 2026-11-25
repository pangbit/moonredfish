///|
async test "per-heater metrics preserve exact seconds and sensor order without source reads" {
  let heater = "/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B"
  let metrics = heater + "/Telemetry/heating"
  let sensor = heater + "/Sensors/power"
  let temp = heater + "/Sensors/temperature"
  let payload = @json.parse(
    (
      #|{"Id":"heat",
      #|"PrePowerOnHeatingTimeSeconds":0,"RuntimeHeatingTimeSeconds":9007199254740993,
      #|"PowerWatts":{"Reading":24.75,"DataSourceUri":"/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B/Sensors/power"},
      #|"TemperatureReadingsCelsius":[
      #|{"Reading":25.25,"DataSourceUri":"/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B/Sensors/temperature"},
      #|{"Reading":null},{"Reading":0}],
      #|"TemperatureReadingsCelsius@odata.count":4}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (heater, { "Id": "B", "Metrics": { "@odata.id": Json::string(metrics) } }),
      (metrics, payload),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  guard client.get_heater(heater).metrics(client) is Value(result) &&
    result.temperature_readings_celsius is Value([first, unreported, zero]) &&
    result.power_watts is Value(power) else {
    fail("expected reported heater observations")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(result.pre_power_on_seconds.value(), Some(0L))
  assert_eq(result.runtime_seconds.value(), Some(9007199254740993L))
  assert_eq(result.temperature_readings_count.value(), Some(4))
  assert_eq(first.reading.value(), Some(25.25))
  assert_eq(first.data_source_uri().value(), Some(temp))
  assert_true(unreported.reading is Null)
  assert_eq(zero.reading.value(), Some(0.0))
  assert_eq(power.reading.value(), Some(24.75))
  assert_eq(power.data_source_uri().value(), Some(sensor))
  assert_eq(client.get_heater_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [heater, metrics, metrics])
}

///|
async test "heater metrics retain absent, null, and one inline measurement before reading the link" {
  let heater = "/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B"
  let metrics = heater + "/Telemetry/heating"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(heater, {}).heater().metrics(client) is Missing)
  assert_true(
    parse_resource(heater, { "Metrics": null }).heater().metrics(client) is Null,
  )
  let owner = parse_resource(heater, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "metrics",
      "RuntimeHeatingTimeSeconds": null,
      "TemperatureReadingsCelsius": [],
    },
  }).heater()
  guard owner.metrics(client) is Value(result) else {
    fail("expected inline metrics")
  }
  assert_true(
    result.runtime_seconds is Null && result.pre_power_on_seconds is Missing,
  )
  assert_true(result.temperature_readings_celsius is Value([]))
  try owner.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the next call to read the advertised metrics")
  }
}

///|
test "heater measurements reject inexact or wrongly shaped selected responses" {
  let path = "/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B/Metrics"
  for
    raw in [
      "{\"RuntimeHeatingTimeSeconds\":9223372036854775808}", "{\"PrePowerOnHeatingTimeSeconds\":3.25}",
      "{\"PowerWatts\":48.25}", "{\"TemperatureReadingsCelsius\":[null]}",
    ] {
    try
      parse_resource(path, @json.parse(raw, preserve_number_repr=true)).heater_metrics()
    catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed heater metrics to fail")
    }
  }
}
