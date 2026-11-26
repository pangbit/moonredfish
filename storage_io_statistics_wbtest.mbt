///|
test "saved file system and volume decode their own embedded I/O records" {
  let fs = parse_resource("/redfish/v1/StorageServices/demo/FileSystems/A", {
    "IOStatistics": { "ReadIORequests": 22, "WriteIOKiBytes": null },
    "Metrics": { "IOStatistics": { "ReadIORequests": 3, "WriteIOKiBytes": 9 } },
  }).file_system()
  guard fs.embedded_io_statistics() is Value(f) else { fail("expected file system statistics") }
  assert_true(f.read_io_requests is Value(22L) && f.write_io_kib is Null)
  let json = @json.parse(
    (
      #|{"IOStatistics":{"ReadIORequests":0,"WriteIORequests":9007199254740993,
      #| "ReadIORequestTime":"PT0.005S"},"Metrics":{"IOStatistics":{"ReadIORequests":11,"NonIORequests":1}}}
    ),
    preserve_number_repr=true,
  )
  let volume = parse_resource("/redfish/v1/Storage/demo/Volumes/A", json).volume()
  guard volume.embedded_io_statistics() is Value(v) else { fail("expected volume statistics") }
  assert_true(v.read_io_requests is Value(0L) && v.write_io_requests is Value(9007199254740993L))
  assert_true(v.read_io_request_time is Value("PT0.005S") && v.non_io_requests is Missing)
}

///|
test "embedded I/O retains absent, null and empty objects independently of Metrics" {
  let metric : Json = { "IOStatistics": { "ReadIORequests": 7 } }
  let cases : Array[Json] = [
    { "Metrics": metric },
    { "Metrics": metric, "IOStatistics": null },
    { "Metrics": metric, "IOStatistics": {} },
  ]
  for body in cases {
    let fs = parse_resource("/redfish/v1/StorageServices/demo/FileSystems/A", body).file_system()
    let vol = parse_resource("/redfish/v1/Storage/demo/Volumes/A", body).volume()
    for embedded in [fs.embedded_io_statistics(), vol.embedded_io_statistics()] {
      match body {
        { "IOStatistics": Null, .. } => assert_true(embedded is Null)
        { "IOStatistics": _, .. } => {
          guard embedded is Value(empty) else { fail("expected empty I/O object") }
          assert_true(empty.read_io_requests is Missing)
        }
        _ => assert_true(embedded is Missing)
      }
    }
  }
}
