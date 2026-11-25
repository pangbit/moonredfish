///|
async test "port metrics keep physical port counts separate from adapter and function totals" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
  let ports = adapter + "/Ports"
  let port = ports + "/0"
  let uri = port + "/Telemetry/wire"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let wire = @json.parse(
    (
      #|{"RXBytes":9007199254740993,"TXBytes":9007199254740992,
      #| "RXErrors":0,"TXErrors":null,"Networking":{"RXDiscards":12},
      #| "Actions":{"#PortMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        adapter,
        {
          "Ports": link(ports),
          "Metrics": link(adapter + "/Telemetry/adapter"),
          "NetworkDeviceFunctions": link(adapter + "/Functions"),
        },
      ),
      (ports, { "Members": [link(port)] }),
      (
        port,
        {
          "LinkStatus": "LinkUp",
          "Metrics": link(uri),
          "Links": { "EthernetInterfaces": [link(port + "/Interfaces/0")] },
        },
      ),
      (uri, wire),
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
  let owner = client.get(adapter).network_adapter()
  guard owner.ports(client).items is Value([physical]) else {
    fail("expected the declared physical port")
  }
  assert_eq(reads, [adapter, ports, port])
  guard physical.metrics(client) is Value(metrics) else {
    fail("expected declared port metrics")
  }
  assert_eq(metrics.resource.uri, uri)
  assert_eq(metrics.rx_bytes.value(), Some(9007199254740993L))
  assert_eq(metrics.tx_bytes.value(), Some(9007199254740992L))
  assert_eq(metrics.rx_errors.value(), Some(0L))
  assert_true(metrics.tx_errors is Null)
  assert_eq(reads, [adapter, ports, port, uri])
  assert_eq(client.get_port_metrics(uri).resource.uri, uri)
  assert_eq(reads, [adapter, ports, port, uri, uri])
}

///|
async test "missing or null port metrics do not fetch and inline data is consumed once" {
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let uri = port + "/Telemetry/wire"
  let fake = Client::from_inventory(Map([(uri, { "RXErrors": 4 })]))
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(parse_resource(port, {}).port().metrics(client) is Missing)
  assert_true(
    parse_resource(port, { "Metrics": null }).port().metrics(client) is Null,
  )
  let physical = parse_resource(port, {
    "Metrics": { "@odata.id": Json::string(uri), "Id": "saved", "RXErrors": 0 },
  }).port()
  guard physical.metrics(client) is Value(cached) else {
    fail("expected the expanded port counters")
  }
  assert_eq(cached.rx_errors.value(), Some(0L))
  assert_true(cached.tx_errors is Missing)
  assert_eq(reads, [])
  guard physical.metrics(client) is Value(latest) else {
    fail("expected the declared URI following expanded counters")
  }
  assert_eq(latest.rx_errors.value(), Some(4L))
  assert_eq(reads, [uri])
}

///|
test "physical port counters reject fractional, wrong-type and overflowing integers" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/wire"
  for
    raw in [
      "{\"RXBytes\":9223372036854775808}", "{\"TXErrors\":2.5}", "{\"RXErrors\":\"3\"}",
    ] {
    let payload = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(uri, payload).port_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected typed port counters to reject malformed data")
    }
  }
}
