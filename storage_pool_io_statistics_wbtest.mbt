///|
async test "pool metrics preserve reported I/O counts, kibibytes and duration text independently" {
  let pool = "/redfish/v1/StorageServices/catalog/B/Pools/B"
  let uri = pool + "/Telemetry/live"
  let wire = @json.parse(
    (
      #|{"IOStatistics":{
      #| "ReadIORequests":9007199254740993,"WriteIORequests":0,"NonIORequests":null,
      #| "ReadHitIORequests":18,"WriteHitIORequests":7,
      #| "ReadIOKiBytes":9007199254740992,"WriteIOKiBytes":4096,
      #| "ReadIORequestTime":"PT1H3.125S","WriteIORequestTime":"PT0S","NonIORequestTime":null}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        pool,
        {
          "Metrics": { "@odata.id": Json::string(uri) },
          "IOStatistics": { "ReadIORequests": 999, "NonIORequests": 12 },
        },
      ),
      (uri, wire),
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
  let pool = client.get_storage_pool(pool)
  guard pool.metrics(client) is Value(metric) &&
    metric.io_statistics() is Value(statistics) else {
    fail("expected already reported I/O statistics on the metrics resource")
  }
  assert_eq(statistics.read_io_requests.value(), Some(9007199254740993L))
  assert_eq(statistics.write_io_requests.value(), Some(0L))
  assert_true(statistics.non_io_requests is Null)
  assert_eq(statistics.read_hit_io_requests.value(), Some(18L))
  assert_eq(statistics.write_hit_io_requests.value(), Some(7L))
  assert_eq(statistics.read_io_kib.value(), Some(9007199254740992L))
  assert_eq(statistics.write_io_kib.value(), Some(4096L))
  assert_eq(statistics.read_io_request_time.value(), Some("PT1H3.125S"))
  assert_eq(statistics.write_io_request_time.value(), Some("PT0S"))
  assert_true(statistics.non_io_request_time is Null)
  assert_eq(reads, [pool.resource.uri, uri])
}

///|
test "optional statistics are not confused with an empty object, a missing or a zero field" {
  let uri = "/redfish/v1/StorageServices/catalog/B/Pools/B/Telemetry/live"
  let absent = parse_resource(uri, {}).storage_pool_metrics()
  let explicit = parse_resource(uri, { "IOStatistics": null }).storage_pool_metrics()
  let empty = parse_resource(uri, { "IOStatistics": {} }).storage_pool_metrics()
  assert_true(absent.io_statistics() is Missing)
  assert_true(explicit.io_statistics() is Null)
  guard empty.io_statistics() is Value(stats) else {
    fail("expected the empty statistics object")
  }
  assert_true(
    stats.read_io_kib is Missing &&
    stats.write_io_requests is Missing &&
    stats.read_io_request_time is Missing,
  )
}

///|
test "malformed I/O counters do not prevent independent pool metrics reads" {
  let uri = "/redfish/v1/StorageServices/catalog/B/Pools/B/Telemetry/live"
  for
    raw in [
      "false", "{\"ReadIOKiBytes\":9223372036854775808}", "{\"WriteIORequests\":2.5}",
      "{\"NonIORequestTime\":22}",
    ] {
    let wire = @json.parse(
      "{\"CompressionSavingsBytes\":0,\"IOStatistics\":" + raw + "}",
      preserve_number_repr=true,
    )
    let metrics = parse_resource(uri, wire).storage_pool_metrics()
    assert_eq(metrics.compression_savings_bytes.value(), Some(0L))
    try metrics.io_statistics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ =>
        fail("expected the independent I/O summary to reject malformed fields")
    }
  }
}
