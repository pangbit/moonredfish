///|
async test "remote PCIe port counters retain each outbound transaction and drop category" {
  let port = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0"
  let uri = port + "/Telemetry/wire"
  let body = @json.parse(
    (
      #|{"RXBytes":256,"TXBytes":128,"PCIeMetrics":{
      #| "OutboundReadTLPBytes":9007199254740993,"OutboundReadTLPCount":9007199254740992,
      #| "OutboundWriteTLPBytes":1024,"OutboundWriteTLPCount":12,
      #| "OutboundCompletionTLPBytes":256,"OutboundCompletionTLPCount":7,
      #| "CompletionCreditExhaustionDrops":0,"NPCreditExhaustionDrops":null,
      #| "TagUnavailabilityDrops":1},
      #| "PCIeErrors":{"CorrectableErrorCount":99}}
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
  let owner = client.get(port).port()
  guard owner.metrics(client) is Value(result) &&
    result.pcie_metrics() is Value(pcie) else {
    fail("expected the already reported PCIe port observation")
  }
  assert_eq(pcie.outbound_read_tlp_bytes.value(), Some(9007199254740993L))
  assert_eq(pcie.outbound_read_tlp_count.value(), Some(9007199254740992L))
  assert_eq(pcie.outbound_write_tlp_bytes.value(), Some(1024L))
  assert_eq(pcie.outbound_write_tlp_count.value(), Some(12L))
  assert_eq(pcie.outbound_completion_tlp_bytes.value(), Some(256L))
  assert_eq(pcie.outbound_completion_tlp_count.value(), Some(7L))
  assert_eq(pcie.completion_credit_exhaustion_drops.value(), Some(0L))
  assert_true(pcie.np_credit_exhaustion_drops is Null)
  assert_eq(pcie.tag_unavailability_drops.value(), Some(1L))
  assert_eq(result.rx_bytes.value(), Some(256L))
  assert_eq(result.tx_bytes.value(), Some(128L))
  assert_eq(reads, [port, uri])
}

///|
test "port PCIe values have independent presence and malformed fields do not alter base counters" {
  let uri = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0/Telemetry/wire"
  assert_true(parse_resource(uri, {}).port_metrics().pcie_metrics() is Missing)
  assert_true(
    parse_resource(uri, { "PCIeMetrics": null }).port_metrics().pcie_metrics()
    is Null,
  )
  guard parse_resource(uri, { "PCIeMetrics": {} }).port_metrics().pcie_metrics()
    is Value(pcie) else {
    fail("expected a reported empty object")
  }
  assert_true(
    pcie.outbound_read_tlp_bytes is Missing &&
    pcie.tag_unavailability_drops is Missing,
  )
  for
    raw in [
      "false", "{\"OutboundReadTLPCount\":9223372036854775808}", "{\"TagUnavailabilityDrops\":2.5}",
    ] {
    let value = @json.parse(
      "{\"TXErrors\":0,\"PCIeMetrics\":" + raw + "}",
      preserve_number_repr=true,
    )
    let base = parse_resource(uri, value).port_metrics()
    assert_eq(base.tx_errors.value(), Some(0L))
    try base.pcie_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed nested counters to fail separately")
    }
  }
}
