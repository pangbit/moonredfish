///|
async test "reported lane metrics keep local identifiers, source order and separate transceiver totals" {
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let uri = port + "/Telemetry/wire"
  let body = @json.parse(
    (
      #|{"Transceivers":[
      #| {"RXInputPowerMilliWatts":0.9,"ByLane":[
      #|  {"LaneId":2,"RXInputPowerMilliWatts":0.125,"TXOutputPowerMilliWatts":0.25,"TXBiasCurrentMilliAmps":3.125},
      #|  {"LaneId":0,"RXInputPowerMilliWatts":0.0,"TXOutputPowerMilliWatts":null},
      #|  {"LaneId":18446744073709551615,"RXInputPowerMilliWatts":0.25}]},
      #| {"RXInputPowerMilliWatts":0.7,"ByLane":[{"LaneId":0,"RXInputPowerMilliWatts":0.375},
      #|  {"LaneId":null,"TXBiasCurrentMilliAmps":0}]},
      #| {"ByLane":[]}]}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([(port, { "Metrics": { "@odata.id": Json::string(uri) } }), (uri, body)]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  guard client.get(port).port().metrics(client) is Value(metrics) &&
    metrics.transceivers() is Value([first, second, empty]) &&
    first.by_lane() is Value([a, b, c]) &&
    second.by_lane() is Value([d, e]) else {
    fail("expected two independent sets of lane readings")
  }
  assert_eq([a.lane_id.value(), b.lane_id.value(), c.lane_id.value()], [
    Some(2UL),
    Some(0UL),
    Some(18446744073709551615UL),
  ])
  assert_eq(d.lane_id.value(), Some(0UL))
  assert_true(e.lane_id is Null)
  assert_eq(a.rx_input_power_milliwatts.value(), Some(0.125))
  assert_eq(a.tx_output_power_milliwatts.value(), Some(0.25))
  assert_eq(a.tx_bias_current_milliamps.value(), Some(3.125))
  assert_eq(b.rx_input_power_milliwatts.value(), Some(0.0))
  assert_true(b.tx_output_power_milliwatts is Null)
  assert_true(b.tx_bias_current_milliamps is Missing)
  assert_eq(d.rx_input_power_milliwatts.value(), Some(0.375))
  assert_eq(e.tx_bias_current_milliamps.value(), Some(0.0))
  assert_true(empty.by_lane() is Value([]))
  assert_eq(first.rx_input_power_milliwatts.value(), Some(0.9))
  assert_eq(second.rx_input_power_milliwatts.value(), Some(0.7))
  assert_eq(reads, [port, uri])
}

///|
test "lane presence is independent and malformed lane data cannot invalidate transceiver totals" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/wire"
  let record = parse_resource(uri, {
    "Transceivers": [{}, { "ByLane": null }, { "ByLane": [{}] }],
  }).port_metrics()
  guard record.transceivers() is Value([a, b, c]) &&
    c.by_lane() is Value([unnamed]) else {
    fail("expected preserved lane field presence")
  }
  assert_true(a.by_lane() is Missing)
  assert_true(b.by_lane() is Null)
  assert_true(unnamed.lane_id is Missing)
  for
    raw in [
      "false", "[null]", "[{\"LaneId\":-1}]", "[{\"LaneId\":1.5}]", "[{\"LaneId\":18446744073709551616}]",
      "[{\"TXOutputPowerMilliWatts\":\"0.5\"}]",
    ] {
    let json = @json.parse(
      "{\"Transceivers\":[{\"SupplyVoltage\":3.3,\"ByLane\":" + raw + "}]}",
      preserve_number_repr=true,
    )
    guard parse_resource(uri, json).port_metrics().transceivers()
      is Value([one]) else {
      fail("expected the transceiver totals to decode independently")
    }
    assert_eq(one.supply_voltage.value(), Some(3.3))
    try one.by_lane() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected an invalid lane value to fail independently")
    }
  }
  let numeric_only = parse_resource(uri, {
    "Transceivers": [
      { "ByLane": [{ "LaneId": Json::number(9007199254740993UL.to_double()) }] },
    ],
  }).port_metrics()
  guard numeric_only.transceivers() is Value([one]) else {
    fail("expected the transceiver totals after a parsed lane lost its digits")
  }
  try one.by_lane() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a rounded large lane identifier to be rejected")
  }
}
