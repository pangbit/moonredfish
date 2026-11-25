///|
async test "battery telemetry reads reported charge and stored energy without calculating either" {
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/EnergyStorage/B"
  let metrics = battery + "/Telemetry/live"
  let sensor = battery + "/Sensors/charge"
  let snapshot = Client::from_inventory(
    Map([
      (
        battery,
        {
          "Id": "B",
          "ChargeState": "Charging",
          "CapacityRatedAmpHours": 8,
          "CapacityRatedWattHours": 96,
          "Metrics": { "@odata.id": Json::string(metrics) },
        },
      ),
      (
        metrics,
        {
          "Id": "live",
          "ChargePercent": {
            "Reading": 67.5,
            "DataSourceUri": Json::string(sensor),
          },
          "StoredChargeAmpHours": { "Reading": 5.25 },
          "StoredEnergyWattHours": { "Reading": 63 },
          "CellVoltages": [{ "Reading": 3.6 }, { "Reading": 3.65 }],
          "CellVoltages@odata.count": 3,
          "InputCurrentAmps": { "Reading": 1.25 },
          "InputVoltage": { "Reading": 13.2 },
          "OutputCurrentAmps": [{ "Reading": 0 }, { "Reading": null }],
          "OutputCurrentAmps@odata.count": 2,
          "OutputVoltages": [{ "Reading": 12.1 }, { "Reading": 5.0 }],
          "OutputVoltages@odata.count": 2,
          "TemperatureCelsius": { "Reading": 27.75 },
          "DischargeCycles": 17.5,
          "CRate": 0.16,
          "ERate": 0.17,
          "Status": { "Health": "OK" },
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
  let unit = client.get_battery(battery)
  guard unit.metrics(client) is Value(result) else {
    fail("expected declared battery metrics")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(unit.charge_state.value(), Some("Charging"))
  assert_eq(unit.capacity_rated_amp_hours.value(), Some(8.0))
  assert_eq(unit.capacity_rated_watt_hours.value(), Some(96.0))
  for
    pair in [
      (result.charge_percent, 67.5),
      (result.stored_charge_amp_hours, 5.25),
      (result.stored_energy_watt_hours, 63.0),
      (result.input_current_amps, 1.25),
      (result.input_voltage_volts, 13.2),
      (result.temperature_celsius, 27.75),
    ] {
    let (reading, expected) = pair
    guard reading is Value(excerpt) else { fail("expected battery telemetry") }
    assert_eq(excerpt.reading.value(), Some(expected))
  }
  guard result.charge_percent is Value(charge) &&
    result.cell_voltages_volts is Value([first, second]) &&
    result.output_current_amps is Value([zero, unknown]) &&
    result.output_voltages_volts is Value([primary, secondary]) &&
    result.status is Value(health) else {
    fail("expected recorded sensor arrays")
  }
  assert_eq(charge.data_source_uri().value(), Some(sensor))
  assert_eq([first.reading.value(), second.reading.value()], [
    Some(3.6),
    Some(3.65),
  ])
  assert_eq(zero.reading.value(), Some(0.0))
  assert_true(unknown.reading is Null)
  assert_eq([primary.reading.value(), secondary.reading.value()], [
    Some(12.1),
    Some(5.0),
  ])
  assert_eq(result.cell_voltages_count.value(), Some(3))
  assert_eq(result.output_current_count.value(), Some(2))
  assert_eq(result.output_voltages_count.value(), Some(2))
  assert_eq(result.discharge_cycles.value(), Some(17.5))
  assert_eq(result.c_rate.value(), Some(0.16))
  assert_eq(result.e_rate.value(), Some(0.17))
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(client.get_battery_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [battery, metrics, metrics])
}

///|
async test "battery metrics distinguish missing, null and inline zero from a failed link" {
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/EnergyStorage/B"
  let metrics = battery + "/Telemetry/live"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(battery, {}).battery().metrics(client) is Missing)
  let no_sample = parse_resource(battery, { "Metrics": null }).battery()
  assert_true(no_sample.metrics(client) is Null)
  let inline = parse_resource(battery, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "sample",
      "ChargePercent": { "Reading": 0 },
      "StoredChargeAmpHours": { "Reading": null },
      "OutputCurrentAmps": [],
    },
  }).battery()
  guard inline.metrics(client) is Value(result) &&
    result.charge_percent is Value(charge) &&
    result.stored_charge_amp_hours is Value(stored) else {
    fail("expected inline metrics without an additional read")
  }
  assert_eq(charge.reading.value(), Some(0.0))
  assert_true(
    stored.reading is Null && result.stored_energy_watt_hours is Missing,
  )
  assert_true(result.output_current_amps is Value([]))
  try inline.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected second read to follow the advertised URI")
  }
}

///|
test "battery metrics reject malformed arrays and number types" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/EnergyStorage/B/Metrics"
  for
    body in [
      ({ "ChargePercent": 100 } : Json),
      { "CellVoltages": [false] },
      { "OutputVoltages@odata.count": -1 },
      { "ERate": "0.17" },
    ] {
    try parse_resource(uri, body).battery_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed readings to fail")
    }
  }
}
