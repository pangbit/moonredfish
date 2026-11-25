///|
async test "adapter metrics keep aggregate NIC traffic, host-bus utilization, and NC-SI distinct" {
  let enclosure = "/redfish/v1/Chassis/rack"
  let adapters = enclosure + "/NetworkAdapters"
  let adapter = adapters + "/B"
  let uri = adapter + "/Telemetry/counters"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let reading = @json.parse(
    (
      #|{"CPUCorePercent":23.5,"HostBusRXPercent":0,"HostBusTXPercent":null,
      #| "RXBytes":9007199254740993,"TXBytes":9007199254740992,
      #| "RXUnicastFrames":16,"TXUnicastFrames":17,"RXMulticastFrames":3,"TXMulticastFrames":0,
      #| "NCSIRXBytes":256,"NCSITXBytes":null,"NCSIRXFrames":2,
      #| "Actions":{"#NetworkAdapterMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (enclosure, { "NetworkAdapters": link(adapters) }),
      (adapters, { "Members": [link(adapter)] }),
      (
        adapter,
        {
          "Metrics": link(uri),
          "Ports": link(adapter + "/Ports"),
          "NetworkDeviceFunctions": link(adapter + "/Functions"),
        },
      ),
      (uri, reading),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let chassis = client.get(enclosure).chassis_info()
  guard chassis.network_adapters(client).items is Value([nic]) else {
    fail("expected known chassis adapter")
  }
  assert_eq(reads, [enclosure, adapters, adapter])
  guard nic.metrics(client) is Value(metrics) else {
    fail("expected the declared adapter metrics")
  }
  assert_eq(metrics.resource.uri, uri)
  assert_eq(metrics.cpu_core_percent.value(), Some(23.5))
  assert_eq(metrics.host_bus_rx_percent.value(), Some(0.0))
  assert_true(metrics.host_bus_tx_percent is Null)
  assert_eq(metrics.rx_bytes.value(), Some(9007199254740993L))
  assert_eq(metrics.tx_bytes.value(), Some(9007199254740992L))
  assert_eq(metrics.rx_unicast_frames.value(), Some(16L))
  assert_eq(metrics.tx_unicast_frames.value(), Some(17L))
  assert_eq(metrics.rx_multicast_frames.value(), Some(3L))
  assert_eq(metrics.tx_multicast_frames.value(), Some(0L))
  assert_eq(metrics.ncsi_rx_bytes.value(), Some(256L))
  assert_true(metrics.ncsi_tx_bytes is Null)
  assert_eq(metrics.ncsi_rx_frames.value(), Some(2L))
  assert_true(metrics.ncsi_tx_frames is Missing)
  assert_eq(reads, [enclosure, adapters, adapter, uri])
  assert_eq(client.get_network_adapter_metrics(uri).resource.uri, uri)
  assert_eq(reads, [enclosure, adapters, adapter, uri, uri])
}

///|
async test "missing and null adapter metrics do not fetch, and inline metrics are used once" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
  let uri = adapter + "/Telemetry/counters"
  let snapshot = Client::from_inventory(Map([(uri, { "RXBytes": 64 })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(adapter, {}).network_adapter()
  let explicit = parse_resource(adapter, { "Metrics": null }).network_adapter()
  assert_true(absent.metrics(client) is Missing)
  assert_true(explicit.metrics(client) is Null)
  let nic = parse_resource(adapter, {
    "Metrics": {
      "@odata.id": Json::string(uri),
      "Id": "snapshot",
      "RXBytes": 0,
    },
  }).network_adapter()
  guard nic.metrics(client) is Value(cached) else {
    fail("expected already provided counters")
  }
  assert_eq(cached.rx_bytes.value(), Some(0L))
  assert_eq(reads, [])
  guard nic.metrics(client) is Value(latest) else {
    fail("expected the declared URI after consuming inline metrics")
  }
  assert_eq(latest.rx_bytes.value(), Some(64L))
  assert_eq(reads, [uri])
}

///|
test "counter decoding rejects fractional and overflowing wire integers" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Telemetry/counters"
  for
    raw in [
      "{\"RXBytes\":9223372036854775808}", "{\"NCSIRXFrames\":2.5}", "{\"TXMulticastFrames\":\"3\"}",
    ] {
    let payload = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(uri, payload).network_adapter_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected an invalid reported counter to be rejected")
    }
  }
}
