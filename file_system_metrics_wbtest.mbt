///|
async test "file-system metrics preserve exact savings and resolve the observed scope" {
  let uri = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
  let metrics = uri + "/Telemetry/live"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Metrics": {
            "@odata.id": Json::string(metrics),
            "Id": "live",
            "CompressionSavingsBytes": Json::number(
              9007199254740993L.to_double(),
              repr="9007199254740993",
            ),
            "DeduplicationSavingsBytes": 0,
            "ThinProvisioningSavingsBytes": null,
            "IOStatistics": {
              "ReadIORequests": 0,
              "WriteIOKiBytes": 33,
              "WriteIORequestTime": "PT0.003S",
            },
          },
          "IOStatistics": { "ReadIORequests": 22 },
          "ExportedShares": { "@odata.id": uri + "/unrequested-shares" },
        },
      ),
      (
        metrics,
        { "Id": "live", "DeduplicationSavingsBytes": 32, "IOStatistics": null },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get_file_system(uri)
  assert_eq(seen, [uri])
  guard owner.metrics(client) is Value(first) else {
    fail("expected expanded file-system metrics")
  }
  assert_eq(first.resource.uri, metrics)
  assert_eq(first.compression_savings_bytes.value(), Some(9007199254740993L))
  assert_eq(first.deduplication_savings_bytes.value(), Some(0L))
  assert_true(first.thin_provisioning_savings_bytes is Null)
  let io = first.io_statistics().value().unwrap()
  assert_eq(io.read_io_requests.value(), Some(0L))
  assert_eq(io.write_io_kib.value(), Some(33L))
  assert_eq(io.write_io_request_time.value(), Some("PT0.003S"))
  assert_eq(seen, [uri])
  guard owner.metrics(client) is Value(next) else {
    fail("expected a later read of the explicitly advertised metrics")
  }
  assert_eq(next.deduplication_savings_bytes.value(), Some(32L))
  assert_true(next.compression_savings_bytes is Missing)
  assert_true(next.io_statistics() is Null)
  assert_eq(seen, [uri, metrics])
  let direct = client.get_file_system_metrics(metrics)
  assert_eq(direct.resource.uri, metrics)
  assert_eq(seen, [uri, metrics, metrics])
}

///|
async test "missing or null file-system metrics do not substitute older embedded statistics" {
  let uri = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
  let missing = parse_resource(uri, {
    "IOStatistics": { "ReadIORequests": 44 },
    "Links": { "Metrics": { "@odata.id": uri + "/wrong-location" } },
  }).file_system()
  let unset = parse_resource(uri, {
    "Metrics": null,
    "IOStatistics": { "ReadIORequests": 3 },
  }).file_system()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(missing.metrics(client) is Missing)
  assert_true(unset.metrics(client) is Null)
  assert_eq(seen, [])
}
