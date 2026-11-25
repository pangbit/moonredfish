///|
async test "port transceiver totals retain mW, mA, V and the reported wavelength spelling" {
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let uri = port + "/Telemetry/wire"
  let fake = Client::from_inventory(
    Map([
      (port, { "Metrics": { "@odata.id": Json::string(uri) } }),
      (
        uri,
        {
          "RXBytes": 1048576,
          "Transceivers": [
            {
              "RXInputPowerMilliWatts": 0.375,
              "TXOutputPowerMilliWatts": 0.65,
              "TXBiasCurrentMilliAmps": 7.25,
              "SupplyVoltage": 3.31,
              "WavelengthNanometers": "01310.0",
              "ByLane": [{ "LaneId": 0, "RXInputPowerMilliWatts": 0.125 }],
            },
            {
              "RXInputPowerMilliWatts": null,
              "TXOutputPowerMilliWatts": 0.0,
              "SupplyVoltage": 3.28,
            },
          ],
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let resource = client.get(port).port()
  guard resource.metrics(client) is Value(metrics) &&
    metrics.transceivers() is Value([optic, alternate]) else {
    fail("expected reported transceivers in source order")
  }
  assert_eq(metrics.rx_bytes.value(), Some(1048576L))
  assert_eq(optic.rx_input_power_milliwatts.value(), Some(0.375))
  assert_eq(optic.tx_output_power_milliwatts.value(), Some(0.65))
  assert_eq(optic.tx_bias_current_milliamps.value(), Some(7.25))
  assert_eq(optic.supply_voltage.value(), Some(3.31))
  assert_eq(optic.wavelength_nanometers.value(), Some("01310.0"))
  assert_true(alternate.rx_input_power_milliwatts is Null)
  assert_eq(alternate.tx_output_power_milliwatts.value(), Some(0.0))
  assert_true(alternate.tx_bias_current_milliamps is Missing)
  assert_eq(alternate.supply_voltage.value(), Some(3.28))
  assert_true(alternate.wavelength_nanometers is Missing)
  assert_eq(reads, [port, uri])
}

///|
test "transceiver array presence and decoding do not change base metrics" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/wire"
  assert_true(parse_resource(uri, {}).port_metrics().transceivers() is Missing)
  assert_true(
    parse_resource(uri, { "Transceivers": null }).port_metrics().transceivers()
    is Null,
  )
  assert_true(
    parse_resource(uri, { "Transceivers": [] }).port_metrics().transceivers()
    is Value([]),
  )
  for
    raw in [
      "false", "[null]", "[{\"WavelengthNanometers\":1310}]", "[{\"SupplyVoltage\":\"3.3\"}]",
    ] {
    let payload = @json.parse(
      "{\"TXErrors\":0,\"Transceivers\":" + raw + "}",
      preserve_number_repr=true,
    )
    let metrics = parse_resource(uri, payload).port_metrics()
    assert_eq(metrics.tx_errors.value(), Some(0L))
    try metrics.transceivers() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ =>
        fail("expected malformed transceiver telemetry to fail independently")
    }
  }
}
