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
  assert_eq(circuit.nominal_voltage.value(), Some("AC200To240V"))
  assert_eq(circuit.nominal_frequency_hz.value(), Some(50.0))
  assert_eq(circuit.rated_current_amps.value(), Some(16.25))
  assert_eq(v.reading.value(), Some(209.5))
  assert_eq(v.data_source_uri().value(), Some(source))
  assert_eq(a.reading.value(), Some(0.0))
  assert_eq(hz.reading.value(), Some(49.8))
  assert_eq(w.reading.value(), Some(12.3))
  assert_eq(energy.reading.value(), Some(1.25))
  assert_true(load.reading is Null)
  assert_eq(reads, [path])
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
