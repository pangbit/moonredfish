///|
async test "circuit measurements are local and remain distinct from nominal or rated values" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Inputs/B"
  let source = "/redfish/v1/PowerEquipment/Sensors/voltage"
  let snapshot = Client::from_inventory(
    Map([
      (
        path,
        {
          "Id": "B",
          "CircuitType": "Mains",
          "UserLabel": "Demo B", "CriticalCircuit": true, "ElectricalSourceName": "Demo/Feed 2",
          "ElectricalSourceManagerURI": "urn:example:demo-manager",
          "NominalVoltage": "AC200To240V",
          "NominalFrequencyHz": 50,
          "RatedCurrentAmps": 16.25,
          "Voltage": { "Reading": 209.5, "DataSourceUri": Json::string(source) },
          "CurrentAmps": { "Reading": 0 },
          "FrequencyHz": { "Reading": 49.8 },
          "PowerWatts": { "Reading": 12.3 },
          "PowerLoadPercent": { "Reading": null },
          "EnergykWh": { "Reading": 1.25, "LifetimeReading": 13 },
          "PolyPhaseVoltage": {
            "Line1ToNeutral": { "Reading": 209.5 },
            "Line2ToNeutral": { "Reading": 210 },
          },
          "Actions": {
            "#Circuit.ResetMetrics": {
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
  let circuit = client.get_circuit(path)
  let measurements = circuit.measurements()
  guard measurements.voltage_volts is Value(v) &&
    measurements.current_amps is Value(a) &&
    measurements.frequency_hz is Value(hz) &&
    measurements.power_watts is Value(w) &&
    measurements.power_load_percent is Value(load) &&
    measurements.energy_kwh is Value(energy) else {
    fail("expected the independently supplied measured excerpts")
  }
  assert_true(circuit.user_label() is Value("Demo B") && circuit.critical_circuit() is Value(true))
  assert_true(circuit.electrical_source_name() is Value("Demo/Feed 2"))
  assert_eq(circuit.nominal_voltage.value(), Some("AC200To240V"))
  assert_true(circuit.phase_wiring_type() is Missing)
  assert_true(circuit.voltage_type() is Missing)
  assert_true(circuit.plug_type() is Missing)
  assert_eq(circuit.nominal_frequency_hz.value(), Some(50.0))
  assert_eq(circuit.rated_current_amps.value(), Some(16.25))
  assert_eq(v.reading.value(), Some(209.5))
  assert_eq(v.data_source_uri().value(), Some(source))
  assert_eq(a.reading.value(), Some(0.0))
  assert_eq(hz.reading.value(), Some(49.8))
  assert_eq(w.reading.value(), Some(12.3))
  assert_eq(energy.reading.value(), Some(1.25))
  assert_true(load.reading is Null)
  guard circuit.polyphase_voltage_volts() is Value(pairs) && pairs.line1_to_neutral is Value(l1) &&
    pairs.line2_to_neutral is Value(l2) else { fail("expected both saved line-to-neutral readings") }
  assert_true(l1.reading is Value(209.5) && l2.reading is Value(210.0))
  assert_true(pairs.line1_to_line2 is Missing && circuit.polyphase_current_amps() is Missing)
  assert_true(circuit.unbalanced_current_percent() is Missing && circuit.unbalanced_voltage_percent() is Missing)
  assert_eq(reads, [path])
}

///|
test "circuit and outlet retain the availability and order of electrical consumer labels" {
  let samples : Array[Json] = [
    {}, { "ElectricalContext": null, "ElectricalConsumerNames": null },
    { "ElectricalContext": "FutureConductor", "ElectricalConsumerNames": [] },
    { "ElectricalConsumerNames": ["Z", null, "", "A", "Z"] },
  ]
  for body in samples {
    let resource = parse_resource("/redfish/v1/PowerEquipment/demo", body)
    let circuit = resource.circuit()
    let outlet = resource.outlet()
    for (context, names) in [
      (circuit.electrical_context(), circuit.electrical_consumer_names()),
      (outlet.electrical_context(), outlet.electrical_consumer_names()),
    ] {
      match body {
        { "ElectricalContext": Null, .. } => assert_true(context is Null && names is Null)
        { "ElectricalContext": String(_), .. } =>
          assert_true(context is Value("FutureConductor") && names is Value([]))
        { "ElectricalConsumerNames": _, .. } =>
          assert_true(context is Missing && names is Value([Value("Z"), Null, Value(""), Value("A"), Value("Z")]))
        _ => assert_true(context is Missing && names is Missing)
      }
    }
  }
}

///|
test "circuit power and breaker observations retain independent values and availability" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let idle = parse_resource(path, {
    "BreakerState": "Normal", "PowerState": "On", "PowerStateInTransition": false,
    "PowerWatts": { "Reading": 0 },
  }).circuit()
  assert_true(idle.breaker_state() is Value("Normal") && idle.power_state() is Value("On"))
  assert_true(idle.power_state_in_transition() is Value(false))

  let partial = parse_resource(path, {
    "BreakerState": null, "PowerStateInTransition": true, "PowerWatts": { "Reading": 475 },
  }).circuit()
  assert_true(partial.breaker_state() is Null && partial.power_state() is Missing)
  assert_true(partial.power_state_in_transition() is Value(true))

  let future = parse_resource(path, {
    "BreakerState": "FutureBreaker", "PowerState": "FuturePower",
  }).circuit()
  assert_true(future.breaker_state() is Value("FutureBreaker") && future.power_state() is Value("FuturePower"))
  assert_true(future.power_state_in_transition() is Missing)

  let unavailable = parse_resource(path, { "PowerState": null, "PowerStateInTransition": null }).circuit()
  assert_true(unavailable.breaker_state() is Missing && unavailable.power_state() is Null)
  assert_true(unavailable.power_state_in_transition() is Null)
}

///|
test "saved circuit labels and critical designation preserve reported and unavailable values" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let unassigned = parse_resource(path, {
    "UserLabel": "", "CriticalCircuit": false, "ElectricalSourceName": "",
  }).circuit()
  assert_true(unassigned.user_label() is Value(""))
  assert_true(unassigned.critical_circuit() is Value(false))
  assert_true(unassigned.electrical_source_name() is Value(""))

  let missing = parse_resource(path, {
    "Name": "Demo circuit", "ElectricalSourceManagerURI": "urn:example:demo-manager",
    "ElectricalConsumerNames": ["Demo load"],
  }).circuit()
  assert_true(missing.user_label() is Missing)
  assert_true(missing.critical_circuit() is Missing)
  assert_true(missing.electrical_source_name() is Missing)

  let unavailable = parse_resource(path, {
    "UserLabel": null, "CriticalCircuit": null, "ElectricalSourceName": null,
  }).circuit()
  assert_true(unavailable.user_label() is Null)
  assert_true(unavailable.critical_circuit() is Null)
  assert_true(unavailable.electrical_source_name() is Null)
}

///|
test "circuit physical specifications preserve unknown and unavailable values" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let future = parse_resource(path, {
    "PhaseWiringType": "FutureWiring", "VoltageType": "FutureVoltage", "PlugType": "FuturePlug",
  }).circuit()
  assert_true(future.phase_wiring_type() is Value("FutureWiring"))
  assert_true(future.voltage_type() is Value("FutureVoltage"))
  assert_true(future.plug_type() is Value("FuturePlug"))
  assert_true(future.nominal_voltage is Missing && future.measurements().voltage_volts is Missing)
  let partial = parse_resource(path, {
    "PhaseWiringType": null, "PlugType": "IEC_60309_516P6", "NominalVoltage": "AC400V",
  }).circuit()
  assert_true(partial.phase_wiring_type() is Null && partial.voltage_type() is Missing)
  assert_true(partial.plug_type() is Value("IEC_60309_516P6"))
  let unavailable = parse_resource(path, { "VoltageType": null, "PlugType": null }).circuit()
  assert_true(unavailable.phase_wiring_type() is Missing)
  assert_true(unavailable.voltage_type() is Null && unavailable.plug_type() is Null)
}

///|
test "circuit imbalance percentages retain excerpt and reading availability" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let saved = parse_resource(path, {
    "UnbalancedCurrentPercent": { "Reading": 0 },
    "UnbalancedVoltagePercent": { "Reading": 1.625 },
  }).circuit()
  guard saved.unbalanced_current_percent() is Value(current) &&
    saved.unbalanced_voltage_percent() is Value(voltage) else {
    fail("expected two reported imbalance excerpts")
  }
  assert_true(current.reading is Value(0.0) && voltage.reading is Value(1.625))
  let sparse = parse_resource(path, {
    "UnbalancedCurrentPercent": {}, "UnbalancedVoltagePercent": { "Reading": null },
  }).circuit()
  guard sparse.unbalanced_current_percent() is Value(empty) &&
    sparse.unbalanced_voltage_percent() is Value(unavailable) else {
    fail("expected both saved excerpts")
  }
  assert_true(empty.reading is Missing && unavailable.reading is Null)
  let partial = parse_resource(path, { "UnbalancedCurrentPercent": null }).circuit()
  assert_true(partial.unbalanced_current_percent() is Null && partial.unbalanced_voltage_percent() is Missing)
}

///|
test "circuit phase groups preserve missing, null and empty excerpts independently" {
  let uri = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let c = parse_resource(uri, {
    "PolyPhaseCurrentAmps": { "Line1": null, "Neutral": { "Reading": 0 } },
    "PolyPhaseVoltage": { "Line1ToLine2": {}, "Line1ToNeutral": { "Reading": null } },
  }).circuit()
  guard c.polyphase_current_amps() is Value(amps) && amps.neutral is Value(neutral) &&
    c.polyphase_voltage_volts() is Value(volts) && volts.line1_to_line2 is Value(line_pair) &&
    volts.line1_to_neutral is Value(to_neutral) else { fail("expected named excerpts") }
  assert_true(amps.line1 is Null && amps.line3 is Missing && neutral.reading is Value(0.0))
  assert_true(line_pair.reading is Missing && to_neutral.reading is Null)
  let absent = parse_resource(uri, { "Voltage": { "Reading": 225 }, "PolyPhaseCurrentAmps": null }).circuit()
  assert_true(absent.polyphase_voltage_volts() is Missing && absent.polyphase_current_amps() is Null)
  let empty = parse_resource(uri, { "PolyPhaseVoltage": {}, "CurrentAmps": { "Reading": 3 } }).circuit()
  guard empty.polyphase_voltage_volts() is Value(group) else { fail("expected an empty voltage group") }
  assert_true(group.line3_to_neutral is Missing && empty.polyphase_current_amps() is Missing)
}

///|
test "circuit power and energy excerpts stay at their reported conductor pairs" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let circuit = parse_resource(path, {
    "PowerWatts": { "Reading": 475 },
    "EnergykWh": { "Reading": 121.75 },
    "PolyPhasePowerWatts": { "Line1ToLine2": { "Reading": 0, "ApparentVA": 1.5 }, "Line1ToNeutral": null },
    "PolyPhaseEnergykWh": {
      "Line1ToNeutral": { "Reading": null, "LifetimeReading": 18.75 },
      "Line1ToLine2": {},
    },
  }).circuit()
  guard circuit.polyphase_power_watts() is Value(p) && circuit.polyphase_energy_kwh() is Value(e) &&
    p.line1_to_line2 is Value(w) && e.line1_to_line2 is Value(empty) &&
    e.line1_to_neutral is Value(kwh) else { fail("expected the declared pairs") }
  assert_true(w.sensor.reading is Value(0.0) && w.apparent_va is Value(1.5))
  assert_true(p.line1_to_neutral is Null && p.line2_to_line3 is Missing)
  assert_true(empty.sensor.reading is Missing && empty.lifetime_kwh is Missing)
  assert_true(kwh.sensor.reading is Null && kwh.lifetime_kwh is Value(18.75))
  let scalar = circuit.measurements()
  guard scalar.power_watts is Value(total_w) && scalar.energy_kwh is Value(total_kwh) else {
    fail("expected the reported circuit totals")
  }
  assert_true(total_w.reading is Value(475.0) && total_kwh.reading is Value(121.75))
  let absent = parse_resource(path, {
    "PowerWatts": { "Reading": 475 }, "EnergykWh": { "Reading": 121.75 }, "PolyPhasePowerWatts": null,
  }).circuit()
  assert_true(absent.polyphase_power_watts() is Null && absent.polyphase_energy_kwh() is Missing)
}

///|
test "scalar circuit details remain independent of the conductor pairs" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
  let circuit = parse_resource(path, {
    "PowerWatts": { "Reading": 12, "ApparentVA": null },
    "EnergykWh": { "LifetimeReading": 0 },
    "PolyPhasePowerWatts": { "Line1ToNeutral": { "Reading": 8, "ApparentVA": 10 } },
    "PolyPhaseEnergykWh": { "Line1ToNeutral": { "Reading": 4, "LifetimeReading": 7 } },
  }).circuit()
  guard circuit.total_power_excerpt() is Value(power) && circuit.total_energy_excerpt() is Value(energy) else {
    fail("expected scalar excerpts")
  }
  assert_true(power.sensor.reading is Value(12.0) && power.apparent_va is Null)
  assert_true(energy.sensor.reading is Missing && energy.lifetime_kwh is Value(0.0))
  let partial = parse_resource(path, {
    "PolyPhasePowerWatts": { "Line1ToNeutral": { "Reading": 8 } }, "EnergykWh": null,
  }).circuit()
  assert_true(partial.total_power_excerpt() is Missing && partial.total_energy_excerpt() is Null)
}

///|
test "a circuit may report one sensor in its scalar and line-to-neutral power excerpts" {
  let source = "/redfish/v1/PowerEquipment/RackPDUs/1/Sensors/PowerA1"
  let reported : Json = { "Reading": 937.4, "DataSourceUri": Json::string(source) }
  let circuit = parse_resource("/redfish/v1/PowerEquipment/RackPDUs/1/Branches/A", {
    "PowerWatts": reported, "PolyPhasePowerWatts": { "Line1ToNeutral": reported },
  }).circuit()
  guard circuit.measurements().power_watts is Value(total) && circuit.polyphase_power_watts() is Value(pairs) &&
    pairs.line1_to_neutral is Value(phase) else { fail("expected both declared occurrences") }
  for reading in [total, phase.sensor] {
    assert_true(reading.reading is Value(937.4) && reading.data_source_uri() is Value(uri) && uri == source)
  }
}

///|
test "missing circuit readings are not filled by ratings or polyphase summaries" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Inputs/A"
  let circuit = parse_resource(path, {
    "NominalFrequencyHz": 50,
    "RatedCurrentAmps": 0,
    "Voltage": null,
    "PolyPhaseCurrentAmps": { "Line1": { "Reading": 3 } },
    "EnergykWh": {},
  }).circuit()
  let data = circuit.measurements()
  assert_true(
    data.voltage_volts is Null &&
    data.current_amps is Missing &&
    data.frequency_hz is Missing,
  )
  guard data.energy_kwh is Value(excerpt) else {
    fail("expected open energy excerpt")
  }
  assert_true(excerpt.reading is Missing)
  let nonnumeric = parse_resource(path, { "CurrentAmps": { "Reading": "0" } }).circuit()
  try nonnumeric.measurements() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected measured current to reject a string")
  }
}
