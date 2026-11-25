///|
async test "service metrics report only observed metrics on the service's own URI" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let uri = service + "/Telemetry/current"
  let body = @json.parse(
    (
      #|{"CompressionSavingsBytes":0,"DeduplicationSavingsBytes":9007199254740993,
      #| "ThinProvisioningSavingsBytes":null,"IOStatistics":{"ReadIOKiBytes":9007199254740992,
      #| "WriteIORequests":16,"NonIORequests":null,"WriteIORequestTime":"PT3.25S"}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        service,
        {
          "Metrics": { "@odata.id": Json::string(uri) },
          "StoragePools": { "@odata.id": Json::string(service + "/Pools") },
          "Volumes": { "@odata.id": Json::string(service + "/Exports") },
          "StorageSubsystems": [
            { "@odata.id": "/redfish/v1/Systems/node/Storage/array" },
          ],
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
  let owner = client.get_storage_service(service)
  assert_eq(reads, [service])
  guard owner.metrics(client) is Value(value) &&
    value.io_statistics() is Value(stats) else {
    fail("expected the declared Swordfish metrics and their optional I/O data")
  }
  assert_eq(value.resource.uri, uri)
  assert_eq(value.compression_savings_bytes.value(), Some(0L))
  assert_eq(value.deduplication_savings_bytes.value(), Some(9007199254740993L))
  assert_true(value.thin_provisioning_savings_bytes is Null)
  assert_eq(stats.read_io_kib.value(), Some(9007199254740992L))
  assert_eq(stats.write_io_requests.value(), Some(16L))
  assert_true(
    stats.non_io_requests is Null && stats.read_io_requests is Missing,
  )
  assert_eq(stats.write_io_request_time.value(), Some("PT3.25S"))
  assert_eq(reads, [service, uri])
  assert_eq(client.get_storage_service_metrics(uri).resource.uri, uri)
  assert_eq(reads, [service, uri, uri])
}

///|
async test "an expanded service metrics resource is used once without fetching unadvertised targets" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let uri = service + "/Telemetry/current"
  let fake = Client::from_inventory(
    Map([(uri, { "CompressionSavingsBytes": 512 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(service, {}).storage_service()
  let empty = parse_resource(service, { "Metrics": null }).storage_service()
  assert_true(absent.metrics(client) is Missing)
  assert_true(empty.metrics(client) is Null)
  let owner = parse_resource(service, {
    "Metrics": {
      "@odata.id": Json::string(uri),
      "Id": "saved",
      "CompressionSavingsBytes": 0,
    },
  }).storage_service()
  guard owner.metrics(client) is Value(first) else {
    fail("expected service metrics from the supplied expanded resource")
  }
  assert_eq(first.compression_savings_bytes.value(), Some(0L))
  assert_true(first.io_statistics() is Missing)
  assert_eq(reads, [])
  guard owner.metrics(client) is Value(next) else {
    fail("expected the declared service link after the expanded result")
  }
  assert_eq(next.compression_savings_bytes.value(), Some(512L))
  assert_eq(reads, [uri])
}

///|
test "a malformed I/O statistics object is separate from service savings" {
  let uri = "/redfish/v1/StorageServices/catalog/B/Telemetry/current"
  let result = parse_resource(uri, {
    "CompressionSavingsBytes": 0,
    "IOStatistics": { "WriteIORequests": 1.5 },
  }).storage_service_metrics()
  assert_eq(result.compression_savings_bytes.value(), Some(0L))
  try result.io_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a wrongly typed I/O total to fail independently")
  }
}
