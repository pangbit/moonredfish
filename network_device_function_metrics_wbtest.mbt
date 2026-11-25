///|
async test "function metrics keep exact function traffic and independently reported queue data" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
  let func = adapter + "/Functions/0"
  let uri = func + "/Telemetry/live"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let reading = @json.parse(
    (
      #|{"RXBytes":9007199254740993,"TXBytes":9007199254740992,
      #| "RXFrames":16,"TXFrames":12,"RXUnicastFrames":12,"TXUnicastFrames":8,
      #| "RXMulticastFrames":2,"TXMulticastFrames":1,
      #| "RXAvgQueueDepthPercent":13.25,"TXAvgQueueDepthPercent":0,
      #| "RXQueuesFull":0,"TXQueuesFull":null,"RXQueuesEmpty":false,
      #| "Ethernet":{"NumOffloadedIPv4Conns":8},
      #| "Actions":{"#NetworkDeviceFunctionMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        func,
        {
          "Metrics": link(uri),
          "Links": {
            "PhysicalNetworkPortAssignment": link(adapter + "/Ports/0"),
            "NetworkAdapter": link(adapter),
          },
        },
      ),
      (uri, reading),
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
  let owner = client.get_network_device_function(func)
  assert_eq(reads, [func])
  guard owner.metrics(client) is Value(metrics) else {
    fail("expected the function's declared metrics")
  }
  assert_eq(metrics.resource.uri, uri)
  assert_eq(metrics.rx_bytes.value(), Some(9007199254740993L))
  assert_eq(metrics.tx_bytes.value(), Some(9007199254740992L))
  assert_eq(metrics.rx_frames.value(), Some(16L))
  assert_eq(metrics.tx_frames.value(), Some(12L))
  assert_eq(metrics.rx_unicast_frames.value(), Some(12L))
  assert_eq(metrics.tx_unicast_frames.value(), Some(8L))
  assert_eq(metrics.rx_multicast_frames.value(), Some(2L))
  assert_eq(metrics.tx_multicast_frames.value(), Some(1L))
  assert_eq(metrics.rx_avg_queue_depth_percent.value(), Some(13.25))
  assert_eq(metrics.tx_avg_queue_depth_percent.value(), Some(0.0))
  assert_eq(metrics.rx_queues_full.value(), Some(0L))
  assert_true(
    metrics.tx_queues_full is Null && metrics.tx_queues_empty is Missing,
  )
  assert_eq(metrics.rx_queues_empty.value(), Some(false))
  assert_eq(reads, [func, uri])
  assert_eq(client.get_network_device_function_metrics(uri).resource.uri, uri)
  assert_eq(reads, [func, uri, uri])
}

///|
async test "network function metrics use expanded data once and do not infer a URI" {
  let func = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Functions/0"
  let uri = func + "/Telemetry/live"
  let fake = Client::from_inventory(
    Map([(uri, { "RXQueuesEmpty": null, "TXQueuesFull": 1 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(func, {}).network_device_function()
  let explicit = parse_resource(func, { "Metrics": null }).network_device_function()
  assert_true(absent.metrics(client) is Missing)
  assert_true(explicit.metrics(client) is Null)
  let owner = parse_resource(func, {
    "Metrics": {
      "@odata.id": Json::string(uri),
      "Id": "expanded",
      "RXQueuesEmpty": true,
      "TXQueuesFull": 0,
    },
  }).network_device_function()
  guard owner.metrics(client) is Value(cached) else {
    fail("expected first expanded result")
  }
  assert_eq(cached.rx_queues_empty.value(), Some(true))
  assert_eq(cached.tx_queues_full.value(), Some(0L))
  assert_eq(reads, [])
  guard owner.metrics(client) is Value(latest) else {
    fail("expected linked result after consuming inline metrics")
  }
  assert_true(latest.rx_queues_empty is Null)
  assert_eq(latest.tx_queues_full.value(), Some(1L))
  assert_eq(reads, [uri])
}

///|
test "network function metrics reject wrongly typed or overflowing generic counters" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Functions/0/Telemetry/live"
  for
    raw in [
      "{\"RXBytes\":9223372036854775808}", "{\"TXQueuesFull\":2.5}", "{\"TXQueuesEmpty\":0}",
    ] {
    let reading = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(uri, reading).network_device_function_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid function metrics to be rejected")
    }
  }
}
