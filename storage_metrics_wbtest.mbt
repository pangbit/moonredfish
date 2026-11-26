///|
async test "storage subsystem metrics do not use subordinate or service reported values" {
  let storage = "/redfish/v1/Systems/node/Storage/array"
  let uri = storage + "/Telemetry/current"
  let reading = @json.parse(
    (
      #|{"StateChangeCount":9007199254740995,"CompressionSavingsBytes":9007199254740993,"DeduplicationSavingsBytes":0,
      #| "ThinProvisioningSavingsBytes":null,"IOStatistics":{"ReadIORequests":9007199254740992,
      #| "ReadIOKiBytes":128,"WriteIORequests":0,"ReadIORequestTime":"PT2S"}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        storage,
        {
          "Metrics": { "@odata.id": Json::string(uri) },
          "Volumes": { "@odata.id": Json::string(storage + "/Volumes") },
          "StoragePools": { "@odata.id": Json::string(storage + "/Pools") },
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
  let subsystem = client.get(storage).storage()
  assert_eq(reads, [storage])
  guard subsystem.metrics(client) is Value(metrics) &&
    metrics.io_statistics() is Value(stats) else {
    fail("expected separately reported subsystem data")
  }
  assert_eq(metrics.resource.uri, uri)
  assert_true(metrics.state_change_count() is Value(9007199254740995L))
  assert_eq(metrics.compression_savings_bytes.value(), Some(9007199254740993L))
  assert_eq(metrics.deduplication_savings_bytes.value(), Some(0L))
  assert_true(metrics.thin_provisioning_savings_bytes is Null)
  assert_eq(stats.read_io_requests.value(), Some(9007199254740992L))
  assert_eq(stats.read_io_kib.value(), Some(128L))
  assert_eq(stats.write_io_requests.value(), Some(0L))
  assert_eq(stats.read_io_request_time.value(), Some("PT2S"))
  assert_true(stats.write_io_kib is Missing)
  assert_eq(reads, [storage, uri])
  assert_eq(client.get_storage_metrics(uri).resource.uri, uri)
  assert_eq(reads, [storage, uri, uri])
}

///|
async test "storage metrics preserve absent/null and consume supplied expanded data once" {
  let storage = "/redfish/v1/Systems/node/Storage/array"
  let uri = storage + "/Telemetry/current"
  let snapshot = Client::from_inventory(
    Map([(uri, { "DeduplicationSavingsBytes": 100 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let none = parse_resource(storage, {}).storage()
  let empty = parse_resource(storage, { "Metrics": null }).storage()
  assert_true(none.metrics(client) is Missing)
  assert_true(empty.metrics(client) is Null)
  let subsystem = parse_resource(storage, {
    "Metrics": {
      "@odata.id": Json::string(uri),
      "Id": "archive",
      "DeduplicationSavingsBytes": 0,
    },
  }).storage()
  guard subsystem.metrics(client) is Value(first) else {
    fail("expected the already expanded reading")
  }
  assert_eq(first.deduplication_savings_bytes.value(), Some(0L))
  assert_eq(reads, [])
  guard subsystem.metrics(client) is Value(second) else {
    fail("expected linked reading after the expanded one")
  }
  assert_eq(second.deduplication_savings_bytes.value(), Some(100L))
  assert_eq(reads, [uri])
}

///|
test "subsystem state changes and nested I/O are decoded independently" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Telemetry/current"
  let metrics = parse_resource(uri, {
    "DeduplicationSavingsBytes": 0,
    "StateChangeCount": 1.5,
    "IOStatistics": { "WriteIORequests": 4.5 },
  }).storage_metrics()
  assert_eq(metrics.deduplication_savings_bytes.value(), Some(0L))
  assert_true(
    metrics.resource.json is { "StateChangeCount": Number(1.5, ..), .. },
  )
  try metrics.state_change_count() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a fractional state change count to be rejected")
  }
  try metrics.io_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected malformed I/O to be independently rejected")
  }
}

///|
test "subsystem state changes retain zero, null and omission" {
  let path = "/redfish/v1/Storage/demo/Metrics"
  assert_true(parse_resource(path, { "StateChangeCount": 0 }).storage_metrics().state_change_count() is Value(0L))
  assert_true(parse_resource(path, { "StateChangeCount": null }).storage_metrics().state_change_count() is Null)
  assert_true(parse_resource(path, { "CompressionSavingsBytes": 9 }).storage_metrics().state_change_count() is Missing)
}
