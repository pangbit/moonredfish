///|
async test "a selected pool reports exact lifetime I/O errors and independent current savings" {
  let pool = "/redfish/v1/StorageServices/catalog/B/Pools/B"
  let metrics = pool + "/Telemetry/live"
  let wire = @json.parse(
    (
      #|{"Id":"pool-live","CorrectableIOReadErrorCount":9007199254740993,
      #| "CorrectableIOWriteErrorCount":0,"UncorrectableIOReadErrorCount":null,
      #| "CompressionSavingsBytes":9007199254740992,"DeduplicationSavingsBytes":64,
      #| "ThinProvisioningSavingsBytes":0,"IOStatistics":{"ReadIOKiBytes":1024}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        pool,
        {
          "Metrics": { "@odata.id": Json::string(metrics) },
          "AllocatedVolumes": { "@odata.id": Json::string(pool + "/Allocated") },
          "IOStatistics": { "ReadIORequests": 999 },
        },
      ),
      (metrics, wire),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let owner = client.get_storage_pool(pool)
  assert_eq(reads, [pool])
  guard owner.metrics(client) is Value(result) else {
    fail("expected the metrics reported by the selected pool")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(
    result.correctable_io_read_error_count.value(),
    Some(9007199254740993L),
  )
  assert_eq(result.correctable_io_write_error_count.value(), Some(0L))
  assert_true(result.uncorrectable_io_read_error_count is Null)
  assert_true(result.uncorrectable_io_write_error_count is Missing)
  assert_eq(result.compression_savings_bytes.value(), Some(9007199254740992L))
  assert_eq(result.deduplication_savings_bytes.value(), Some(64L))
  assert_eq(result.thin_provisioning_savings_bytes.value(), Some(0L))
  assert_eq(client.get_storage_pool_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [pool, metrics, metrics])
}

///|
async test "pool Metrics keeps absence and uses an advertised inline value only once" {
  let pool = "/redfish/v1/StorageServices/catalog/B/Pools/B"
  let metrics = pool + "/Telemetry/live"
  let snapshot = Client::from_inventory(
    Map([(metrics, { "DeduplicationSavingsBytes": 100 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let absent = parse_resource(pool, { "IOStatistics": { "ReadIORequests": 20 } }).storage_pool()
  let empty = parse_resource(pool, { "Metrics": null }).storage_pool()
  assert_true(absent.metrics(client) is Missing)
  assert_true(empty.metrics(client) is Null)
  let owner = parse_resource(pool, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "cache",
      "DeduplicationSavingsBytes": 0,
    },
  }).storage_pool()
  guard owner.metrics(client) is Value(cached) else {
    fail("expected the inline metrics before the advertised URI")
  }
  assert_eq(cached.deduplication_savings_bytes.value(), Some(0L))
  assert_eq(reads, [])
  guard owner.metrics(client) is Value(current) else {
    fail("expected the link after the inline snapshot was consumed")
  }
  assert_eq(current.deduplication_savings_bytes.value(), Some(100L))
  assert_eq(reads, [metrics])
}

///|
test "pool Metrics reads only the selected integer measurements" {
  let metrics = "/redfish/v1/StorageServices/catalog/B/Pools/B/Telemetry/live"
  let reading = parse_resource(metrics, {
    "ConsistencyCheckErrorCount": 1.25,
    "RebuildErrorCount": 2.5,
    "StateChangeCount": 3.5,
    "CompressionSavingsBytes": 0,
  }).storage_pool_metrics()
  assert_eq(reading.compression_savings_bytes.value(), Some(0L))
  assert_true(
    reading.resource.json is { "StateChangeCount": Number(3.5, ..), .. },
  )
  for
    raw in [
      "{\"UncorrectableIOWriteErrorCount\":9223372036854775808}", "{\"ThinProvisioningSavingsBytes\":2.5}",
      "{\"CompressionSavingsBytes\":\"1\"}",
    ] {
    let wire = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(metrics, wire).storage_pool_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected a malformed typed counter to fail")
    }
  }
}
