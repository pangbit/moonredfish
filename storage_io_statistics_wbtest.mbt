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
    let service_uri = "/redfish/v1/StorageServices/demo"
    let service = parse_resource(service_uri, body).storage_service()
    let pool = parse_resource(service_uri + "/StoragePools/A", body).storage_pool()
    for embedded in [
      fs.embedded_io_statistics(), vol.embedded_io_statistics(),
      pool.embedded_io_statistics(), service.embedded_io_statistics(),
    ] {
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

///|
test "pool and service read root I/O independently of modern metrics" {
  let service_uri = "/redfish/v1/StorageServices/demo"
  let pool_body = @json.parse(
    (
      #|{"IOStatistics":{"ReadIORequests":7,"ReadIOKiBytes":9007199254740993,"WriteIORequestTime":null},
      #| "Metrics":{"IOStatistics":{"ReadIORequests":0,"ReadIOKiBytes":1,"WriteIORequestTime":"PT3S"}}}
    ),
    preserve_number_repr=true,
  )
  let pool = parse_resource(service_uri + "/StoragePools/A", pool_body).storage_pool()
  guard pool.embedded_io_statistics() is Value(p) else { fail("expected pool I/O") }
  assert_true(p.read_io_requests is Value(7L) && p.read_io_kib is Value(9007199254740993L))
  assert_true(p.write_io_request_time is Null && p.write_io_requests is Missing)
  let service = parse_resource(service_uri, {
    "IOStatistics": { "ReadIORequests": 45, "WriteIORequests": 0, "WriteIORequestTime": "PT0.250S" },
    "Metrics": { "IOStatistics": { "ReadIORequests": 18, "WriteIORequests": 9 } },
  }).storage_service()
  guard service.embedded_io_statistics() is Value(s) else { fail("expected service I/O") }
  assert_true(s.read_io_requests is Value(45L) && s.write_io_requests is Value(0L))
  assert_true(s.write_io_request_time is Value("PT0.250S") && s.read_io_kib is Missing)
}
