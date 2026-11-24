///|
fn[T : Show] drive_reading_text(
  read : () -> @moonredfish.Field[T] raise @moonredfish.RedfishError,
) -> String {
  try read() catch {
    @moonredfish.InvalidResponse(_) => "invalid"
    _ => "unexpected error"
  } noraise {
    field =>
      match field {
        Missing => "missing"
        Null => "null"
        Value(n) => n.to_string()
      }
  }
}

///|
test "drive block size stays exact alongside capacity and both bus speeds" {
  let prefix = "{\"CapacityBytes\":1048576,\"CapableSpeedGbs\":22.5,\"NegotiatedSpeedGbs\":12"
  let cases = [
    ("", "missing"),
    (",\"BlockSizeBytes\":null", "null"),
    (",\"BlockSizeBytes\":0", "0"),
    (",\"BlockSizeBytes\":512", "512"),
    (",\"BlockSizeBytes\":4096", "4096"),
    (",\"BlockSizeBytes\":9007199254740993", "9007199254740993"),
    (",\"BlockSizeBytes\":9223372036854775807", "9223372036854775807"),
    (",\"BlockSizeBytes\":9223372036854775808", "invalid"),
    (",\"BlockSizeBytes\":4096.0", "invalid"),
    (",\"BlockSizeBytes\":4096.0000000000000001", "invalid"),
    (",\"BlockSizeBytes\":\"4096\"", "invalid"),
    (",\"BlockSizeBytes\":false", "invalid"),
  ]
  for (suffix, expected) in cases {
    let resource = @moonredfish.parse_resource(
      "/redfish/v1/Drives/demo",
      @json.parse(prefix + suffix + "}", preserve_number_repr=true),
    )
    let drive = resource.drive()
    assert_eq(drive_reading_text(() => drive.block_size_bytes()), expected)
    assert_eq(drive.capacity_bytes.value(), Some(1048576.0))
    assert_eq(drive.capable_speed_gbps().value(), Some(22.5))
    assert_eq(drive.negotiated_speed_gbps().value(), Some(12.0))
    let readings = resource.drive_measurements()
    assert_eq(drive_reading_text(() => readings.block_size_bytes()), expected)
    assert_eq(readings.capacity_bytes().value(), Some(1048576.0))
    assert_eq(readings.capable_speed_gbps().value(), Some(22.5))
    assert_eq(readings.negotiated_speed_gbps().value(), Some(12.0))
  }
}

///|
test "a malformed capacity or speed leaves the other drive measurements readable" {
  let cases : Array[(String, Array[String])] = [
    ("CapacityBytes", ["invalid", "512", "22.5", "12"]),
    ("CapableSpeedGbs", ["1048576", "512", "invalid", "12"]),
    ("NegotiatedSpeedGbs", ["1048576", "512", "22.5", "invalid"]),
  ]
  for (key, expected) in cases {
    let fields : Map[String, Json] = {
      "CapacityBytes": 1048576,
      "BlockSizeBytes": 512,
      "CapableSpeedGbs": 22.5,
      "NegotiatedSpeedGbs": 12,
    }
    fields[key] = "invalid"
    let resource = @moonredfish.parse_resource(
      "/redfish/v1/Drives/demo",
      @json.to_json(fields),
    )
    let readings = resource.drive_measurements()
    assert_eq(
      [
        drive_reading_text(() => readings.capacity_bytes()),
        drive_reading_text(() => readings.block_size_bytes()),
        drive_reading_text(() => readings.capable_speed_gbps()),
        drive_reading_text(() => readings.negotiated_speed_gbps()),
      ],
      expected,
    )
  }
}

///|
test "drive block size refuses a large number whose original digits are unavailable" {
  let original : Int64 = 9007199254740993L
  let drive = @moonredfish.parse_resource("/redfish/v1/Drives/demo", {
    "CapacityBytes": 1048576,
    "BlockSizeBytes": Json::number(original.to_double()),
  }).drive()
  assert_eq(drive_reading_text(() => drive.block_size_bytes()), "invalid")
  assert_eq(drive.capacity_bytes.value(), Some(1048576.0))
}
