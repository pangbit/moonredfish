///|
async test "nested port networking preserves exact frames and independent discard and FCS counts" {
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let uri = port + "/Telemetry/wire"
  let body = @json.parse(
    (
      #|{"RXErrors":13,"TXErrors":4,"Networking":{
      #| "RXFrames":9007199254740993,"TXFrames":9007199254740992,
      #| "RXBroadcastFrames":3,"TXBroadcastFrames":4,"RXUnicastFrames":14,"TXUnicastFrames":17,
      #| "RXMulticastFrames":2,"TXMulticastFrames":5,"RXDiscards":0,"TXDiscards":null,
      #| "RXFCSErrors":1,"RDMARXBytes":32768}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        port,
        {
          "Metrics": { "@odata.id": Json::string(uri) },
          "Links": {
            "EthernetInterfaces": [
              { "@odata.id": "/redfish/v1/Chassis/rack/EthernetInterfaces/0" },
            ],
          },
        },
      ),
      (uri, body),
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
  guard owner.metrics(client) is Value(top) && top.networking() is Value(stats) else {
    fail("expected reported counters from the selected port")
  }
  assert_eq(stats.rx_frames.value(), Some(9007199254740993L))
  assert_eq(stats.tx_frames.value(), Some(9007199254740992L))
  assert_eq(stats.rx_broadcast_frames.value(), Some(3L))
  assert_eq(stats.tx_broadcast_frames.value(), Some(4L))
  assert_eq(stats.rx_unicast_frames.value(), Some(14L))
  assert_eq(stats.tx_unicast_frames.value(), Some(17L))
  assert_eq(stats.rx_multicast_frames.value(), Some(2L))
  assert_eq(stats.tx_multicast_frames.value(), Some(5L))
  assert_eq(stats.rx_discards.value(), Some(0L))
  assert_true(stats.tx_discards is Null)
  assert_eq(stats.rx_fcs_errors.value(), Some(1L))
  assert_eq(top.rx_errors.value(), Some(13L))
  assert_eq(top.tx_errors.value(), Some(4L))
  assert_eq(reads, [port, uri])
}

///|
test "the nested port networking object has independent presence and validation" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/wire"
  assert_true(parse_resource(uri, {}).port_metrics().networking() is Missing)
  assert_true(
    parse_resource(uri, { "Networking": null }).port_metrics().networking()
    is Null,
  )
  guard parse_resource(uri, { "Networking": {} }).port_metrics().networking()
    is Value(empty) else {
    fail("expected an empty but reported networking object")
  }
  assert_true(empty.rx_discards is Missing && empty.rx_fcs_errors is Missing)
  for
    value in [
      "false", "{\"RXFrames\":9223372036854775808}", "{\"RXFCSErrors\":1.5}",
    ] {
    let body = @json.parse(
      "{\"TXErrors\":0,\"Networking\":" + value + "}",
      preserve_number_repr=true,
    )
    let metrics = parse_resource(uri, body).port_metrics()
    assert_eq(metrics.tx_errors.value(), Some(0L))
    try metrics.networking() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ =>
        fail(
          "expected wrongly typed networking statistics to fail independently",
        )
    }
  }
}
