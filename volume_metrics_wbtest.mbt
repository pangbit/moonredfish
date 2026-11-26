///|
async test "RAID1 volume metrics read only the volume's reported measurements" {
  let volume = "/redfish/v1/Systems/node/Storage/array/Volumes/data"
  let uri = volume + "/Telemetry/measurements"
  let metrics = @json.parse(
    (
      #|{"Id":"live","CorrectableIOReadErrorCount":9007199254740993,
      #| "ConsistencyCheckCount":9007199254740995,"ConsistencyCheckErrorCount":0,
      #| "RebuildErrorCount":2,"StateChangeCount":5,
      #| "CorrectableIOWriteErrorCount":0,"UncorrectableIOReadErrorCount":null,
      #| "UncorrectableIOWriteErrorCount":1,"DeduplicationSavingsBytes":9007199254740992,
      #| "CompressionSavingsBytes":null,"IOStatistics":{"ReadIORequests":11,
      #| "ReadIOKiBytes":1024,"WriteIORequests":0,"ReadIORequestTime":"PT1.5S"}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        volume,
        {
          "RAIDType": "RAID1",
          "Metrics": { "@odata.id": Json::string(uri) },
          "Links": {
            "Drives": [{ "@odata.id": "/redfish/v1/Drives/0" }],
            "StoragePools": [
              { "@odata.id": "/redfish/v1/StorageServices/demo/Pools/A" },
            ],
          },
          "IOStatistics": { "ReadIORequests": 999 },
        },
      ),
      (uri, metrics),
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
  let owner = client.get(volume).volume()
  assert_eq(owner.raid_type.value(), Some("RAID1"))
  assert_eq(reads, [volume])
  guard owner.metrics(client) is Value(result) &&
    result.io_statistics() is Value(io_stats) else {
    fail("expected the volume metrics resource and contained I/O statistics")
  }
  assert_eq(result.resource.uri, uri)
  assert_true(result.consistency_check_count() is Value(9007199254740995L))
  assert_true(result.consistency_check_error_count() is Value(0L))
  assert_true(result.rebuild_error_count() is Value(2L) && result.state_change_count() is Value(5L))
  assert_eq(
    result.correctable_io_read_error_count.value(),
    Some(9007199254740993L),
  )
  assert_eq(result.correctable_io_write_error_count.value(), Some(0L))
  assert_true(result.uncorrectable_io_read_error_count is Null)
  assert_eq(result.uncorrectable_io_write_error_count.value(), Some(1L))
  assert_true(result.compression_savings_bytes is Null)
  assert_eq(result.deduplication_savings_bytes.value(), Some(9007199254740992L))
  assert_true(result.thin_provisioning_savings_bytes is Missing)
  assert_eq(io_stats.read_io_requests.value(), Some(11L))
  assert_eq(io_stats.read_io_kib.value(), Some(1024L))
  assert_eq(io_stats.write_io_requests.value(), Some(0L))
  assert_eq(io_stats.read_io_request_time.value(), Some("PT1.5S"))
  assert_eq(reads, [volume, uri])
  assert_eq(client.get_volume_metrics(uri).resource.uri, uri)
  assert_eq(reads, [volume, uri, uri])
}

///|
async test "inline volume metrics are used once and absent links do not fall back" {
  let volume = "/redfish/v1/Systems/node/Storage/array/Volumes/data"
  let uri = volume + "/Telemetry/measurements"
  let snapshot = Client::from_inventory(
    Map([(uri, { "CorrectableIOReadErrorCount": 22 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let none = parse_resource(volume, { "IOStatistics": { "ReadIORequests": 99 } }).volume()
  let empty = parse_resource(volume, { "Metrics": null }).volume()
  assert_true(none.metrics(client) is Missing)
  assert_true(empty.metrics(client) is Null)
  let owner = parse_resource(volume, {
    "Metrics": {
      "@odata.id": Json::string(uri),
      "Id": "expanded",
      "CorrectableIOReadErrorCount": 0,
    },
  }).volume()
  guard owner.metrics(client) is Value(inline_value) else {
    fail("expected the supplied expanded reading")
  }
  assert_eq(inline_value.correctable_io_read_error_count.value(), Some(0L))
  assert_eq(reads, [])
  guard owner.metrics(client) is Value(fresh) else {
    fail("expected the linked reading after the expanded result")
  }
  assert_eq(fresh.correctable_io_read_error_count.value(), Some(22L))
  assert_eq(reads, [uri])
}

///|
test "nested stats validation is separate from volume savings" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/data/Telemetry/measurements"
  let result = parse_resource(uri, {
    "CompressionSavingsBytes": 0,
    "ConsistencyCheckCount": 2.5,
    "IOStatistics": { "WriteIOKiBytes": 2.5 },
  }).volume_metrics()
  assert_eq(result.compression_savings_bytes.value(), Some(0L))
  assert_true(
    result.resource.json is { "ConsistencyCheckCount": Number(2.5, ..), .. },
  )
  try result.consistency_check_count() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a fractional check count to be rejected")
  }
  assert_true(result.state_change_count() is Missing)
  try result.io_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected nested noninteger KiB to be independently invalid")
  }
}

///|
test "volume check, rebuild and state counters retain each reported field's presence" {
  let path = "/redfish/v1/Storage/demo/Volumes/A/Metrics"
  let absent = parse_resource(path, {
    "CorrectableIOReadErrorCount": 5, "UncorrectableIOWriteErrorCount": 4,
    "IOStatistics": { "ReadIORequests": 17 },
  }).volume_metrics()
  for field in [absent.consistency_check_count(), absent.consistency_check_error_count(),
                absent.rebuild_error_count(), absent.state_change_count()] {
    assert_true(field is Missing)
  }
  let explicit = parse_resource(path, {
    "ConsistencyCheckCount": null, "ConsistencyCheckErrorCount": null,
    "RebuildErrorCount": null, "StateChangeCount": null,
  }).volume_metrics()
  for field in [explicit.consistency_check_count(), explicit.consistency_check_error_count(),
                explicit.rebuild_error_count(), explicit.state_change_count()] {
    assert_true(field is Null)
  }
  let body =
    #|{"ConsistencyCheckCount":0,"RebuildErrorCount":null,"StateChangeCount":9223372036854775807}
  let partial = parse_resource(path, @json.parse(body, preserve_number_repr=true)).volume_metrics()
  assert_true(partial.consistency_check_count() is Value(0L))
  assert_true(partial.consistency_check_error_count() is Missing && partial.rebuild_error_count() is Null)
  assert_true(partial.state_change_count() is Value(9223372036854775807L))
}
