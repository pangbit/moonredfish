///|
async test "power supply metrics keep input, output, rated capacity and ordered rails separate" {
  let supply = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B"
  let metrics = supply + "/Telemetry/live"
  let rail = supply + "/Sensors/rail1"
  let snapshot = Client::from_inventory(
    Map([
      (
        supply,
        {
          "Id": "B",
          "PowerCapacityWatts": 1600,
          "Status": { "Health": "OK" },
          "Metrics": { "@odata.id": Json::string(metrics) },
        },
      ),
      (
        metrics,
        {
          "Id": "live",
          "EnergykWh": { "Reading": 2.5 },
          "FanSpeedPercent": { "Reading": 39 },
          "FanSpeedsPercent": [{ "Reading": 0 }, { "Reading": 44.5 }],
          "FanSpeedsPercent@odata.count": 2,
          "FrequencyHz": { "Reading": 50 },
          "InputCurrentAmps": { "Reading": 2.75 },
          "InputPowerWatts": { "Reading": 632.5 },
          "InputVoltage": { "Reading": 230 },
          "OutputPowerWatts": { "Reading": 580.25 },
          "RailCurrentAmps": [{ "Reading": 40.5 }, { "Reading": null }],
          "RailCurrentAmps@odata.count": 2,
          "RailPowerWatts": [
            { "Reading": 486, "DataSourceUri": Json::string(rail) },
            { "Reading": 0 },
          ],
          "RailPowerWatts@odata.count": 2,
          "RailVoltage": [{ "Reading": 12 }, { "Reading": 5.1 }],
          "RailVoltage@odata.count": 2,
          "PolyPhaseCurrentAmps": { "Line1": { "Reading": 2.75 } },
          "TemperatureCelsius": { "Reading": 42.25 },
          "Status": { "Health": "Warning" },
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
  let psu = client.get(supply).power_supply()
  guard psu.metrics(client) is Value(result) else {
    fail("expected linked metrics")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(psu.power_capacity_watts.value(), Some(1600.0))
  guard psu.status is Value(psu_status) &&
    result.status is Value(metrics_status) else {
    fail("expected separate health states")
  }
  assert_eq(psu_status.health.value(), Some("OK"))
  assert_eq(metrics_status.health.value(), Some("Warning"))
  for
    pair in [
      (result.energy_kwh, 2.5),
      (result.fan_speed_percent, 39.0),
      (result.frequency_hz, 50.0),
      (result.input_current_amps, 2.75),
      (result.input_power_watts, 632.5),
      (result.input_voltage_volts, 230.0),
      (result.output_power_watts, 580.25),
      (result.temperature_celsius, 42.25),
    ] {
    let (reading, expected) = pair
    guard reading is Value(excerpt) else {
      fail("expected a power supply reading")
    }
    assert_eq(excerpt.reading.value(), Some(expected))
  }
  guard result.fan_speeds_percent is Value([stopped, running]) &&
    result.rail_current_amps is Value([current, unknown]) &&
    result.rail_power_watts is Value([rail1, rail2]) &&
    result.rail_voltage_volts is Value([voltage1, voltage2]) else {
    fail("expected sensor arrays")
  }
  assert_eq(stopped.reading.value(), Some(0.0))
  assert_eq(running.reading.value(), Some(44.5))
  assert_eq(current.reading.value(), Some(40.5))
  assert_true(unknown.reading is Null)
  assert_eq(rail1.data_source_uri().value(), Some(rail))
  assert_eq(rail1.reading.value(), Some(486.0))
  assert_eq(rail2.reading.value(), Some(0.0))
  assert_eq(voltage1.reading.value(), Some(12.0))
  assert_eq(voltage2.reading.value(), Some(5.1))
  for
    count in [
      result.fan_speeds_count,
      result.rail_current_count,
      result.rail_power_count,
      result.rail_voltage_count,
    ] {
    assert_eq(count.value(), Some(2))
  }
  assert_true(
    result.resource.json is { "PolyPhaseCurrentAmps": { "Line1": _, .. }, .. },
  )
  assert_eq(client.get_power_supply_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [supply, metrics, metrics])
}

///|
async test "power supply metrics distinguish legacy, absent, null and unavailable declarations" {
  let supply = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B"
  let metrics = supply + "/Metrics"
  let client = Client::from_inventory(Map([]))
  let old_power = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "PowerSupplies": [{ "MemberId": "B", "LastPowerOutputWatts": 5 }],
  }).power()
  guard old_power.power_supplies is Value([legacy]) else {
    fail("expected one legacy supply")
  }
  assert_true(legacy.metrics(client) is Missing)
  assert_true(
    parse_resource(supply, {}).power_supply().metrics(client) is Missing,
  )
  let null_metrics = parse_resource(supply, { "Metrics": null }).power_supply()
  assert_true(null_metrics.metrics(client) is Null)
  let embedded = parse_resource(supply, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "snapshot",
      "OutputPowerWatts": { "Reading": 0 },
      "RailPowerWatts": [],
    },
  }).power_supply()
  guard embedded.metrics(client) is Value(summary) &&
    summary.output_power_watts is Value(zero) else {
    fail("expected inline metrics")
  }
  assert_eq(zero.reading.value(), Some(0.0))
  assert_true(
    summary.rail_power_watts is Value([]) && summary.rail_power_count is Missing,
  )
  try embedded.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the advertised linked metrics to fail")
  }
}

///|
test "output rail descriptions and excerpt arrays retain every reported position" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
  let rail_list = parse_resource(uri, {
    "OutputRails": [
      null,
      { "NominalVoltage": 12.5, "PhysicalContext": "FutureContext" },
      { "NominalVoltage": 5 },
    ],
  }).power_supply().output_rails()
  guard rail_list is Value([Null, Value(first), Value(second)]) else {
    fail("expected three description slots in saved order")
  }
  assert_true(first.nominal_voltage is Value(12.5) && first.physical_context is Value("FutureContext"))
  assert_true(second.nominal_voltage is Value(5.0) && second.physical_context is Missing)
  assert_true(parse_resource(uri, {}).power_supply().output_rails() is Missing)
  assert_true(parse_resource(uri, { "OutputRails": null }).power_supply().output_rails() is Null)
  assert_true(parse_resource(uri, { "OutputRails": [] }).power_supply().output_rails() is Value([]))
  assert_true(parse_powersupply({ "OutputRails": [] }, None).output_rails() is Missing)

  let metrics = parse_resource(uri + "/Telemetry/sample", {
    "RailCurrentAmps": [null, { "Reading": 0 }],
    "RailPowerWatts": [null, { "Reading": null }, { "Reading": 1.75 }],
    "RailVoltage": [null, {}, { "Reading": 11.9 }, { "Reading": 4.8 }],
    "OutputPowerWatts": { "Reading": 62.75 },
  }).power_supply_metrics()
  guard metrics.rail_current_amps is Value([a0, a1]) &&
    metrics.rail_power_watts is Value([w0, w1, w2]) &&
    metrics.rail_voltage_volts is Value([v0, v1, v2, v3]) else {
    fail("expected the captured lengths of two, three and four")
  }
  for empty in [a0, w0, v0] {
    assert_true(empty.json is Null && empty.reading is Null && empty.data_source_uri() is Null)
  }
  assert_true(a1.reading is Value(0.0) && w1.reading is Null && w2.reading is Value(1.75))
  assert_true(v1.reading is Missing && v2.reading is Value(11.9) && v3.reading is Value(4.8))
  guard metrics.output_power_watts is Value(total) else { fail("expected the reported total") }
  assert_true(total.reading is Value(62.75))
}

///|
test "PSU input phase readings preserve group, conductor and excerpt availability" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/PowerSupplies/A/Metrics"
  let metrics = parse_resource(uri, {
    "PolyPhaseCurrentAmps": {
      "Neutral": { "Reading": 0, "DataSourceUri": "/redfish/v1/Chassis/demo/Sensors/N" },
      "Line2": null,
      "Line3": { "Reading": null },
    },
    "PolyPhaseVoltage": { "Line1ToNeutral": {}, "Line1ToLine2": { "Reading": 400.25 } },
  }).power_supply_metrics()
  guard metrics.polyphase_current_amps() is Value(current) &&
    metrics.polyphase_voltage_volts() is Value(voltage) else { fail("expected both input groups") }
  guard current.neutral is Value(neutral) && current.line3 is Value(line3) &&
    voltage.line1_to_neutral is Value(to_neutral) && voltage.line1_to_line2 is Value(to_line2) else {
    fail("expected the named excerpts")
  }
  assert_true(current.line1 is Missing && current.line2 is Null && line3.reading is Null)
  assert_true(neutral.reading is Value(0.0))
  assert_true(neutral.data_source_uri() is Value("/redfish/v1/Chassis/demo/Sensors/N"))
  assert_true(to_neutral.reading is Missing && to_line2.reading is Value(400.25))
  let ordinary = parse_resource(uri, { "InputVoltage": { "Reading": 234 } }).power_supply_metrics()
  assert_true(ordinary.polyphase_current_amps() is Missing && ordinary.polyphase_voltage_volts() is Missing)
  let empty = parse_resource(uri, { "PolyPhaseCurrentAmps": {}, "PolyPhaseVoltage": null }).power_supply_metrics()
  guard empty.polyphase_current_amps() is Value(declared) else { fail("expected empty group") }
  assert_true(declared.line1 is Missing && declared.neutral is Missing && empty.polyphase_voltage_volts() is Null)
}

///|
test "input phase power and energy preserve the reported pairs and excerpt states" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/PowerSupplies/A/Metrics"
  let metrics = parse_resource(uri, {
    "InputPowerWatts": { "Reading": 700 },
    "EnergykWh": { "Reading": 1200 },
    "RailPowerWatts": [{ "Reading": 31 }],
    "PolyPhasePowerWatts": {
      "Line1ToLine2": { "Reading": 0, "DataSourceUri": "/redfish/v1/Chassis/demo/Sensors/W12" },
      "Line1ToNeutral": null,
      "Line2ToNeutral": {},
    },
    "PolyPhaseEnergykWh": {
      "Line1ToLine2": { "Reading": 11.25 },
      "Line1ToNeutral": { "Reading": null, "LifetimeReading": 23 },
      "Line2ToNeutral": { "Reading": 0 },
    },
  }).power_supply_metrics()
  guard metrics.polyphase_power_watts() is Value(power) &&
    metrics.polyphase_energy_kwh() is Value(energy) else { fail("expected both saved groups") }
  guard power.line1_to_line2 is Value(watts) && energy.line1_to_line2 is Value(kwh) &&
    power.line2_to_neutral is Value(empty) && energy.line1_to_neutral is Value(unread) &&
    energy.line2_to_neutral is Value(zero) else { fail("expected the named excerpts") }
  assert_true(watts.reading is Value(0.0) && kwh.reading is Value(11.25))
  assert_true(watts.data_source_uri() is Value("/redfish/v1/Chassis/demo/Sensors/W12"))
  assert_true(power.line1_to_neutral is Null && empty.reading is Missing)
  assert_true(unread.reading is Null && zero.reading is Value(0.0))
  assert_true(power.line3_to_line1 is Missing && energy.line3_to_line1 is Missing)
  let totals = parse_resource(uri, {
    "InputPowerWatts": { "Reading": 700 }, "EnergykWh": { "Reading": 1200 },
    "RailPowerWatts": [{ "Reading": 31 }],
  }).power_supply_metrics()
  assert_true(totals.polyphase_power_watts() is Missing && totals.polyphase_energy_kwh() is Missing)
  let groups = parse_resource(uri, { "PolyPhasePowerWatts": null, "PolyPhaseEnergykWh": {} }).power_supply_metrics()
  guard groups.polyphase_energy_kwh() is Value(declared) else { fail("expected an empty group") }
  assert_true(groups.polyphase_power_watts() is Null && declared.line1_to_line2 is Missing)
}

///|
test "typed PSU excerpts preserve optional details at their declared measurement positions" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/PowerSupplies/A/Metrics"
  let m = parse_resource(uri, {
    "InputPowerWatts": { "Reading": 80, "ApparentVA": 95.5 },
    "OutputPowerWatts": { "Reading": 70 },
    "EnergykWh": { "Reading": 0, "LifetimeReading": 29.25 },
    "RailPowerWatts": [null, {}, { "Reading": null, "ApparentVA": 0 }],
    "PolyPhasePowerWatts": { "Line1ToNeutral": { "ApparentVA": null }, "Line2ToLine3": null },
    "PolyPhaseEnergykWh": { "Line1ToNeutral": { "LifetimeReading": 0 }, "Line2ToLine3": {} },
  }).power_supply_metrics()
  guard m.input_power_excerpt() is Value(input) && m.output_power_excerpt() is Value(output) &&
    m.total_energy_excerpt() is Value(total) else { fail("expected supply excerpts") }
  assert_true(input.sensor.reading is Value(80.0) && input.apparent_va is Value(95.5))
  assert_true(output.sensor.reading is Value(70.0) && output.apparent_va is Missing)
  assert_true(total.sensor.reading is Value(0.0) && total.lifetime_kwh is Value(29.25))
  guard m.output_rail_power_excerpts() is Value([Null, Value(empty), Value(rail)]) else {
    fail("expected all three rail positions")
  }
  assert_true(empty.apparent_va is Missing && rail.sensor.reading is Null && rail.apparent_va is Value(0.0))
  guard m.input_phase_power_excerpts() is Value(p) && m.input_phase_energy_excerpts() is Value(e) &&
    p.line1_to_neutral is Value(w) && e.line1_to_neutral is Value(k) &&
    e.line2_to_line3 is Value(unreported) else { fail("expected the named input pairs") }
  assert_true(w.apparent_va is Null && k.sensor.reading is Missing && k.lifetime_kwh is Value(0.0))
  assert_true(p.line2_to_line3 is Null && unreported.lifetime_kwh is Missing && e.line3_to_line1 is Missing)
  let partial = parse_resource(uri, { "OutputPowerWatts": null, "PolyPhaseEnergykWh": null }).power_supply_metrics()
  assert_true(partial.input_power_excerpt() is Missing && partial.output_power_excerpt() is Null)
  assert_true(partial.output_rail_power_excerpts() is Missing && partial.total_energy_excerpt() is Missing)
  assert_true(partial.input_phase_power_excerpts() is Missing && partial.input_phase_energy_excerpts() is Null)
}

///|
test "power supply metrics reject invalid counts and selected excerpt types" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B/Metrics"
  let invalid : Array[Json] = [
    { "RailPowerWatts": [false] },
    { "RailCurrentAmps@odata.count": -1 },
    { "FanSpeedPercent": { "Reading": "5" } },
    { "Status": [] },
  ]
  for json in invalid {
    try parse_resource(uri, json).power_supply_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed supply readings to fail")
    }
  }
}
