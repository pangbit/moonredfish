///|
async test "chassis environmental metrics preserve units and never fetch excerpt sources" {
  let rack = "/redfish/v1/Chassis/rack"
  let env = rack + "/Telemetry/environment"
  let sensor = rack + "/Sensors/ambient"
  let power_limit = rack + "/Controls/limit"
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "EnvironmentMetrics": { "@odata.id": Json::string(env) } }),
      (
        env,
        {
          "Id": "environment",
          "AbsoluteHumidity": { "Reading": 7.25 },
          "AmbientTemperatureCelsius": {
            "Reading": 19.75,
            "DataSourceUri": Json::string(sensor),
          },
          "CurrentAmps": { "Reading": 3.5 },
          "DewPointCelsius": { "Reading": null },
          "EnergyJoules": { "Reading": 18000 },
          "EnergykWh": { "Reading": 0.005 },
          "FanSpeedsPercent": [
            { "Reading": 0, "SpeedRPM": 0 },
            { "Reading": 42.5, "SpeedRPM": 2600 },
          ],
          "FanSpeedsPercent@odata.count": 4,
          "HumidityPercent": { "Reading": 40 },
          "PowerLimitWatts": {
            "SetPoint": 900,
            "DataSourceUri": Json::string(power_limit),
          },
          "PowerLoadPercent": { "Reading": 75.25 },
          "PowerWatts": { "Reading": 825.5 },
          "TemperatureCelsius": { "Reading": 26 },
          "Voltage": { "Reading": 230.0 },
        },
      ),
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
  guard client.environment_metrics(client.get(rack)) is Value(result) else {
    fail("expected linked environmental metrics")
  }
  assert_eq(result.resource.uri, env)
  assert_true(result.power_limit_set_point_watts() is Value(900.0))
  guard result.ambient_temperature_celsius is Value(ambient) &&
    result.dew_point_celsius is Value(dew_point) &&
    result.fan_speeds_percent is Value([first, second]) else {
    fail("expected sensor excerpts in service order")
  }
  assert_true(dew_point.reading is Null)
  assert_eq(ambient.data_source_uri().value(), Some(sensor))
  assert_eq(result.fan_speeds_count.value(), Some(4))
  assert_eq(first.reading.value(), Some(0.0))
  assert_eq(second.reading.value(), Some(42.5))
  assert_true(second.json is { "SpeedRPM": Number(2600.0, ..), .. })
  for
    pair in [
      (result.absolute_humidity_g_per_m3, 7.25),
      (result.ambient_temperature_celsius, 19.75),
      (result.current_amps, 3.5),
      (result.energy_joules, 18000.0),
      (result.energy_kwh, 0.005),
      (result.humidity_percent, 40.0),
      (result.power_load_percent, 75.25),
      (result.power_watts, 825.5),
      (result.temperature_celsius, 26.0),
      (result.voltage_volts, 230.0),
    ] {
    let (reading, expected) = pair
    guard reading is Value(excerpt) else { fail("expected a reading") }
    assert_eq(excerpt.reading.value(), Some(expected))
  }
  assert_true(
    result.resource.json
    is { "PowerLimitWatts": { "DataSourceUri": String(uri), .. }, .. } &&
    uri == power_limit,
  )
  assert_eq(client.get_environment_metrics(env).resource.uri, env)
  assert_eq(reads, [rack, env, env])
}

///|
async test "environment links preserve presence, inline snapshots, and read errors" {
  let rack = "/redfish/v1/Chassis/rack"
  let env = rack + "/Telemetry/environment"
  let client = Client::from_inventory(Map([]))
  assert_true(client.environment_metrics(parse_resource(rack, {})) is Missing)
  assert_true(
    client.environment_metrics(
      parse_resource(rack, { "EnvironmentMetrics": null }),
    )
    is Null,
  )
  let chassis = parse_resource(rack, {
    "EnvironmentMetrics": {
      "@odata.id": Json::string(env),
      "Id": "environment",
      "TemperatureCelsius": { "Reading": 0 },
      "FanSpeedsPercent": [],
      "HumidityPercent": null,
    },
  })
  guard client.environment_metrics(chassis) is Value(inline) &&
    inline.temperature_celsius is Value(excerpt) else {
    fail("expected inline zero without fetching")
  }
  assert_eq(excerpt.reading.value(), Some(0.0))
  assert_true(inline.current_amps is Missing && inline.humidity_percent is Null)
  assert_true(
    inline.fan_speeds_percent is Value([]) && inline.fan_speeds_count is Missing,
  )
  try client.environment_metrics(chassis) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ =>
      fail("expected the linked read to fail after consuming the inline result")
  }
}

///|
test "environment power limit reads only the saved set point" {
  let uri = "/redfish/v1/Chassis/rack/Telemetry/environment"
  let limit = fn(record : Json) -> Field[Double] raise RedfishError {
    parse_resource(uri, record).environment_metrics().power_limit_set_point_watts()
  }
  assert_true(limit({ "PowerWatts": { "Reading": 825.5 } }) is Missing)
  assert_true(limit({ "PowerLimitWatts": null }) is Null)
  assert_true(limit({ "PowerLimitWatts": {} }) is Missing)
  assert_true(
    limit({ "PowerLimitWatts": { "Reading": 805, "DefaultSetPoint": 600 } }) is Missing,
  )
  assert_true(limit({ "PowerLimitWatts": { "SetPoint": null } }) is Null)
  assert_true(limit({ "PowerLimitWatts": { "SetPoint": 0, "Reading": 805 } }) is Value(0.0))
  assert_true(limit({ "PowerLimitWatts": { "SetPoint": 900.25 } }) is Value(900.25))
}

///|
test "environment metrics reject malformed selected fields without coercing them" {
  let env = "/redfish/v1/Chassis/rack/Telemetry/environment"
  let invalid : Array[Json] = [
    { "AmbientTemperatureCelsius": 21 },
    { "FanSpeedsPercent": [false] },
    { "FanSpeedsPercent@odata.count": 2.5 },
    { "Voltage": { "Reading": "230" } },
  ]
  for json in invalid {
    try parse_resource(env, json).environment_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed environmental metrics to fail")
    }
  }
}
