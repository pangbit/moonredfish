///|
async test "thermal metrics follow the advertised URI without fetching sensor excerpts" {
  let rack = "/redfish/v1/Chassis/rack"
  let subsystem = rack + "/ThermalSubsystem"
  let metrics = subsystem + "/ThermalMetrics/summary"
  let intake_uri = rack + "/Sensors/inlet"
  let internal = rack + "/Sensors/internal"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(subsystem) }),
      (subsystem, { "ThermalMetrics": link(metrics) }),
      (
        metrics,
        {
          "Id": "thermal",
          "TemperatureSummaryCelsius": {
            "Intake": {
              "Reading": 23.5,
              "DataSourceUri": Json::string(intake_uri),
            },
            "Exhaust": { "Reading": null },
            "Ambient": null,
          },
          "TemperatureReadingsCelsius": [
            {
              "Reading": 0,
              "DataSourceUri": Json::string(internal),
              "DeviceName": "Board",
            },
            { "Reading": 23.5, "DataSourceUri": Json::string(intake_uri) },
            {},
          ],
          "TemperatureReadingsCelsius@odata.count": 3,
          "AirFlowCubicMetersPerMinute": { "Reading": 7.5 },
          "DeltaPressurekPa": { "Reading": -0.125 },
          "PowerWatts": { "Reading": 84.25 },
          "EnergykWh": { "Reading": 1.25, "LifetimeReading": 5.5 },
          "HeaterSummary": {
            "TotalPrePowerOnHeatingTimeSeconds": 0,
            "TotalRuntimeHeatingTimeSeconds": 2700000000,
          },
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
  guard client.thermal_subsystem(client.get(rack)) is Value(owner) &&
    client.thermal_metrics(owner) is Value(result) else {
    fail("expected linked thermal metrics")
  }
  assert_eq(reads, [rack, subsystem, metrics])
  assert_eq(result.resource.uri, metrics)
  guard result.temperature_summary_celsius is Value(summary) &&
    summary.intake is Value(intake) &&
    summary.exhaust is Value(exhaust) else {
    fail("expected temperature summary")
  }
  assert_true(summary.ambient is Null && summary.internal is Missing)
  assert_true(exhaust.reading is Null && exhaust.data_source_uri() is Missing)
  assert_eq(intake.data_source_uri().value(), Some(intake_uri))
  assert_eq(intake.reading.value(), Some(23.5))
  guard result.temperature_readings_celsius is Value([board, inlet, unknown]) else {
    fail("expected contents in declaration order")
  }
  assert_eq(board.data_source_uri().value(), Some(internal))
  assert_true(board.json is { "DeviceName": String("Board"), .. })
  assert_eq(inlet.data_source_uri().value(), Some(intake_uri))
  assert_true(unknown.reading is Missing)
  assert_eq(board.reading.value(), Some(0.0))
  assert_eq(result.temperature_readings_count.value(), Some(3))
  guard result.airflow_cubic_meters_per_minute is Value(airflow) &&
    result.delta_pressure_kpa is Value(pressure) &&
    result.power_watts is Value(power) &&
    result.energy_kwh is Value(energy) &&
    result.heater_summary is Value(heating) else {
    fail("expected the reported thermal measurements")
  }
  assert_eq(airflow.reading.value(), Some(7.5))
  assert_eq(pressure.reading.value(), Some(-0.125))
  assert_eq(power.reading.value(), Some(84.25))
  assert_eq(energy.reading.value(), Some(1.25))
  assert_true(energy.json is { "LifetimeReading": Number(5.5, ..), .. })
  assert_eq(heating.pre_power_on_seconds.value(), Some(0L))
  assert_eq(heating.runtime_seconds.value(), Some(2700000000L))
  assert_eq(client.get_thermal_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [rack, subsystem, metrics, metrics])
}

///|
async test "thermal metrics distinguish absent and null from a failed advertised link" {
  let subsystem = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let metrics = subsystem + "/ThermalMetrics"
  let client = Client::from_inventory(Map([]))
  assert_true(client.thermal_metrics(parse_resource(subsystem, {})) is Missing)
  assert_true(
    client.thermal_metrics(
      parse_resource(subsystem, { "ThermalMetrics": null }),
    )
    is Null,
  )
  let owner = parse_resource(subsystem, {
    "ThermalMetrics": { "@odata.id": Json::string(metrics) },
  })
  try client.thermal_metrics(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the advertised resource failure")
  }
}

///|
test "thermal metrics preserve absent, null, and empty values and reject wrong shapes" {
  let metrics = "/redfish/v1/Chassis/rack/ThermalSubsystem/ThermalMetrics"
  let absent = parse_resource(metrics, {}).thermal_metrics()
  assert_true(absent.temperature_readings_celsius is Missing)
  assert_true(absent.temperature_readings_count is Missing)
  let empty = parse_resource(metrics, {
    "TemperatureReadingsCelsius": [],
    "PowerWatts": null,
    "HeaterSummary": { "TotalRuntimeHeatingTimeSeconds": null },
  }).thermal_metrics()
  assert_true(empty.temperature_readings_celsius is Value([]))
  assert_true(empty.power_watts is Null)
  guard empty.heater_summary is Value(heating) else { fail("expected summary") }
  assert_true(heating.pre_power_on_seconds is Missing)
  assert_true(heating.runtime_seconds is Null)
  let invalid : Array[Json] = [
    { "TemperatureSummaryCelsius": [] },
    { "TemperatureReadingsCelsius": [null] },
    { "TemperatureReadingsCelsius@odata.count": -1 },
    { "DeltaPressurekPa": { "Reading": "1.5" } },
    { "HeaterSummary": { "TotalRuntimeHeatingTimeSeconds": 1.5 } },
  ]
  for json in invalid {
    try parse_resource(metrics, json).thermal_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed metrics to fail")
    }
  }
}

///|
async test "inline thermal metrics are consumed once before bounded linked reads" {
  let subsystem = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let metrics = subsystem + "/Telemetry/summary"
  let owner = parse_resource(subsystem, {
    "ThermalMetrics": {
      "@odata.id": Json::string(metrics),
      "Id": "summary",
      "PowerWatts": { "Reading": 0 },
    },
  })
  let snapshot = Client::from_inventory(
    Map([(metrics, { "Id": "summary", "PowerWatts": { "Reading": 45.5 } })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  guard client.thermal_metrics(owner) is Value(first) &&
    first.power_watts is Value(inline_power) else {
    fail("expected the expanded summary")
  }
  assert_eq(inline_power.reading.value(), Some(0.0))
  assert_true(reads.is_empty())
  guard client.thermal_metrics(owner) is Value(second) &&
    second.power_watts is Value(linked_power) else {
    fail("expected the linked summary")
  }
  assert_eq(linked_power.reading.value(), Some(45.5))
  assert_eq(reads, [metrics])
}
