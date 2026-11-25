///|
async test "drive metrics preserve wire counters larger than exact double integers" {
  let drive = "/redfish/v1/Chassis/rack/Drives/disk0"
  let metrics = drive + "/Telemetry/counters"
  let body = @json.parse(
    (
      #|{"Id":"metrics","BadBlockCount":0,"CorrectableIOReadErrorCount":9007199254740993,
      #|"CorrectableIOWriteErrorCount":null,"UncorrectableIOReadErrorCount":2,
      #|"NativeCommandQueueDepth":4,"ReadIOKiBytes":9223372036854775807,"WriteIOKiBytes":9007199254740995,
      #|"LifetimeStartDateTime":"2026-01-01T00:00:00Z","PowerOnHours":341.5,"NVMeSMART":{}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        drive,
        { "Id": "disk0", "Metrics": { "@odata.id": Json::string(metrics) } },
      ),
      (metrics, body),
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
  guard client.get(drive).drive().metrics(client) is Value(result) else {
    fail("expected reported metrics")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(result.bad_block_count.value(), Some(0L))
  assert_eq(
    result.correctable_read_error_count.value(),
    Some(9007199254740993L),
  )
  assert_true(result.correctable_write_error_count is Null)
  assert_eq(result.uncorrectable_read_error_count.value(), Some(2L))
  assert_true(result.uncorrectable_write_error_count is Missing)
  assert_eq(result.native_command_queue_depth.value(), Some(4L))
  assert_eq(result.read_io_kibibytes.value(), Some(9223372036854775807L))
  assert_eq(result.write_io_kibibytes.value(), Some(9007199254740995L))
  assert_eq(
    result.lifetime_start_datetime.value(),
    Some("2026-01-01T00:00:00Z"),
  )
  assert_eq(result.power_on_hours.value(), Some(341.5))
  assert_true(result.resource.json is { "NVMeSMART": Object(_), .. })
  assert_eq(client.get_drive_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [drive, metrics, metrics])
}

///|
async test "drive metrics distinguish missing and null from one inline read and an unavailable link" {
  let drive = "/redfish/v1/Chassis/rack/Drives/disk0"
  let metrics = drive + "/Telemetry/counters"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(drive, {}).drive().metrics(client) is Missing)
  assert_true(
    parse_resource(drive, { "Metrics": null }).drive().metrics(client) is Null,
  )
  let inline = parse_resource(drive, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "snapshot",
      "WriteIOKiBytes": 0,
    },
  }).drive()
  guard inline.metrics(client) is Value(result) else {
    fail("expected inline metrics")
  }
  assert_eq(result.write_io_kibibytes.value(), Some(0L))
  try inline.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected unavailable advertised link")
  }
}

///|
test "drive counters reject fractional, coerced or out-of-range values" {
  let metrics = "/redfish/v1/Chassis/rack/Drives/disk0/Metrics"
  for
    body in [
      "{\"ReadIOKiBytes\":9223372036854775808}", "{\"WriteIOKiBytes\":-9223372036854775809}",
      "{\"BadBlockCount\":1.5}", "{\"BadBlockCount\":\"2\"}",
    ] {
    let json = @json.parse(body, preserve_number_repr=true)
    try parse_resource(metrics, json).drive_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed drive counters to fail")
    }
  }
}
