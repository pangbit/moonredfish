///|
async test "outlet metrics keep reported measurements separate from rating and operating state" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B"
  let source = "/redfish/v1/PowerEquipment/Sensors/receptacle-voltage"
  let snapshot = Client::from_inventory(
    Map([
      (
        path,
        {
          "Id": "B",
          "OutletType": "IEC_60320_C13",
          "NominalVoltage": "AC230V",
          "RatedCurrentAmps": 9.5,
          "Voltage": { "Reading": 227.5, "DataSourceUri": Json::string(source) },
          "CurrentAmps": { "Reading": 0 },
          "FrequencyHz": { "Reading": 49.95 },
          "PowerWatts": { "Reading": 0 },
          "PowerLoadPercent": { "Reading": null },
          "EnergykWh": { "Reading": 2.25 },
          "PowerState": "Off",
          "Actions": {
            "#Outlet.ResetMetrics": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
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
  let outlet = client.get_outlet(path)
  let metrics = outlet.measurements()
  guard metrics.voltage_volts is Value(voltage) &&
    metrics.current_amps is Value(current) &&
    metrics.frequency_hz is Value(frequency) &&
    metrics.power_watts is Value(power) &&
    metrics.power_load_percent is Value(load) &&
    metrics.energy_kwh is Value(energy) else {
    fail("expected the separately supplied outlet readings")
  }
  assert_eq(outlet.nominal_voltage.value(), Some("AC230V"))
  assert_eq(outlet.rated_current_amps.value(), Some(9.5))
  assert_eq(voltage.reading.value(), Some(227.5))
  assert_eq(voltage.data_source_uri().value(), Some(source))
  assert_eq(current.reading.value(), Some(0.0))
  assert_eq(frequency.reading.value(), Some(49.95))
  assert_eq(power.reading.value(), Some(0.0))
  assert_eq(energy.reading.value(), Some(2.25))
  assert_true(outlet.power_state() is Value("Off") && outlet.power_state_in_transition() is Missing)
  assert_true(load.reading is Null)
  assert_eq(reads, [path])
}

///|
test "saved outlet state and transition have independent availability" {
  let uri = "/redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/8"
  let idle = parse_resource(uri, {
    "UserLabel": "", "PowerState": "On", "PowerStateInTransition": false,
    "PowerWatts": { "Reading": 0 }, "PowerLoadPercent": { "Reading": 0 },
  }).outlet()
  assert_true(idle.user_label() is Value("") && idle.power_state() is Value("On"))
  assert_true(idle.power_state_in_transition() is Value(false))
  let missing = parse_resource(uri, { "PowerWatts": { "Reading": 0 } }).outlet()
  assert_true(missing.user_label() is Missing && missing.power_state() is Missing)
  assert_true(missing.power_state_in_transition() is Missing)
  let partial = parse_resource(uri, {
    "UserLabel": null, "PowerState": null, "PowerStateInTransition": true,
  }).outlet()
  assert_true(partial.user_label() is Null && partial.power_state() is Null)
  assert_true(partial.power_state_in_transition() is Value(true))
  let future = parse_resource(uri, {
    "PowerState": "FutureState", "PowerStateInTransition": null,
  }).outlet()
  assert_true(future.power_state() is Value("FutureState") && future.power_state_in_transition() is Null)
}

///|
test "outlet conductor groups keep missing, null, empty and zero distinct" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/7"
  let outlet = parse_resource(path, {
    "PolyPhaseCurrentAmps": { "Line2": null, "Line3": {}, "Neutral": { "Reading": 0 } },
    "PolyPhaseVoltage": { "Line1ToLine2": { "Reading": 400.5 }, "Line1ToNeutral": { "Reading": null } },
  }).outlet()
  guard outlet.polyphase_current_amps() is Value(amps) && amps.line3 is Value(empty) &&
    amps.neutral is Value(zero) && outlet.polyphase_voltage_volts() is Value(volts) &&
    volts.line1_to_line2 is Value(line) && volts.line1_to_neutral is Value(neutral) else {
    fail("expected the saved outlet excerpts")
  }
  assert_true(amps.line1 is Missing && amps.line2 is Null && empty.reading is Missing)
  assert_true(zero.reading is Value(0.0) && line.reading is Value(400.5) && neutral.reading is Null)
  let partial = parse_resource(path, { "CurrentAmps": { "Reading": 2 }, "PolyPhaseVoltage": null }).outlet()
  assert_true(partial.polyphase_current_amps() is Missing && partial.polyphase_voltage_volts() is Null)
  let declared = parse_resource(path, { "PolyPhaseCurrentAmps": {} }).outlet()
  guard declared.polyphase_current_amps() is Value(group) else { fail("expected an empty group") }
  assert_true(group.line2 is Missing && declared.polyphase_voltage_volts() is Missing)
}

///|
test "outlet scalar excerpts retain independent values and availability" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/7"
  let outlet = parse_resource(path, {
    "PowerWatts": { "Reading": null, "ApparentVA": 0 },
    "EnergykWh": { "Reading": 0, "LifetimeReading": 2.75 },
  }).outlet()
  guard outlet.total_power_excerpt() is Value(power) && outlet.total_energy_excerpt() is Value(energy) else {
    fail("expected both outlet totals")
  }
  assert_true(power.sensor.reading is Null && power.apparent_va is Value(0.0))
  assert_true(energy.sensor.reading is Value(0.0) && energy.lifetime_kwh is Value(2.75))
  let missing = parse_resource(path, { "PowerWatts": {}, "EnergykWh": null }).outlet()
  guard missing.total_power_excerpt() is Value(empty) else { fail("expected a present power excerpt") }
  assert_true(empty.sensor.reading is Missing && empty.apparent_va is Missing && missing.total_energy_excerpt() is Null)
  assert_true(parse_resource(path, {}).outlet().total_power_excerpt() is Missing)
}

///|
test "outlet measurements retain absent fields and never reuse ratings or phase readings" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Receptacles/A"
  let outlet = parse_resource(path, {
    "NominalVoltage": "AC230V",
    "RatedCurrentAmps": 9.5,
    "Voltage": null,
    "EnergykWh": {},
    "PolyPhaseCurrentAmps": { "Line1": { "Reading": 8 } },
  }).outlet()
  let metrics = outlet.measurements()
  assert_true(metrics.voltage_volts is Null && metrics.current_amps is Missing)
  guard metrics.energy_kwh is Value(energy) else {
    fail("expected empty energy excerpt")
  }
  assert_true(energy.reading is Missing)
  let wrong = parse_resource(path, { "CurrentAmps": 0 }).outlet()
  try wrong.measurements() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an invalid non-excerpt field to fail")
  }
}
