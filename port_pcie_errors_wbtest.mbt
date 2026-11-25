///|
async test "remote PCIe reliability counters are exact, independent of transfer and drop observations" {
  let port = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0"
  let uri = port + "/Telemetry/wire"
  let payload = @json.parse(
    (
      #|{"RXErrors":4,"PCIeMetrics":{"CompletionCreditExhaustionDrops":9},
      #| "PCIeErrors":{"CorrectableErrorCount":9007199254740993,"NonFatalErrorCount":0,
      #|  "FatalErrorCount":null,"BadDLLPCount":7,"BadTLPCount":8,"FlowControlTimeoutErrors":2,
      #|  "L0ToRecoveryCount":1,"NAKReceivedCount":3,"NAKSentCount":5,
      #|  "ReplayCount":9007199254740992,"ReplayRolloverCount":0}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (port, { "Metrics": { "@odata.id": Json::string(uri) } }),
      (uri, payload),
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
  let owner = client.get(port).port()
  guard owner.metrics(client) is Value(metrics) &&
    metrics.pcie_errors() is Value(counts) &&
    metrics.pcie_metrics() is Value(transactions) else {
    fail("expected independent local PCIe reliability and traffic observations")
  }
  assert_eq(counts.correctable_error_count.value(), Some(9007199254740993L))
  assert_eq(counts.non_fatal_error_count.value(), Some(0L))
  assert_true(counts.fatal_error_count is Null)
  assert_eq(counts.bad_dllp_count.value(), Some(7L))
  assert_eq(counts.bad_tlp_count.value(), Some(8L))
  assert_eq(counts.flow_control_timeout_errors.value(), Some(2L))
  assert_eq(counts.l0_to_recovery_count.value(), Some(1L))
  assert_eq(counts.nak_received_count.value(), Some(3L))
  assert_eq(counts.nak_sent_count.value(), Some(5L))
  assert_eq(counts.replay_count.value(), Some(9007199254740992L))
  assert_eq(counts.replay_rollover_count.value(), Some(0L))
  assert_true(counts.unsupported_request_count is Missing)
  assert_eq(transactions.completion_credit_exhaustion_drops.value(), Some(9L))
  assert_eq(metrics.rx_errors.value(), Some(4L))
  assert_eq(reads, [port, uri])
}

///|
test "optional PCIe error decoding does not suppress base or transaction counters" {
  let uri = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0/Telemetry/wire"
  assert_true(parse_resource(uri, {}).port_metrics().pcie_errors() is Missing)
  assert_true(
    parse_resource(uri, { "PCIeErrors": null }).port_metrics().pcie_errors()
    is Null,
  )
  guard parse_resource(uri, { "PCIeErrors": {} }).port_metrics().pcie_errors()
    is Value(empty) else {
    fail("expected a reported empty PCIe error object")
  }
  assert_true(
    empty.replay_count is Missing && empty.fatal_error_count is Missing,
  )
  for
    raw in [
      "false", "{\"ReplayCount\":9223372036854775808}", "{\"BadTLPCount\":1.5}",
    ] {
    let payload = @json.parse(
      "{\"RXErrors\":0,\"PCIeMetrics\":{\"OutboundReadTLPCount\":9},\"PCIeErrors\":" +
      raw +
      "}",
      preserve_number_repr=true,
    )
    let view = parse_resource(uri, payload).port_metrics()
    assert_eq(view.rx_errors.value(), Some(0L))
    assert_eq(
      view.pcie_metrics().value().unwrap().outbound_read_tlp_count.value(),
      Some(9L),
    )
    try view.pcie_errors() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed error counters to fail independently")
    }
  }
}
