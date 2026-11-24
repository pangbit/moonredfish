///|
fn drive_speed_text(field : @moonredfish.Field[Double]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(speed) => speed.to_string()
  }
}

///|
test "drive reports capable and negotiated bus speeds independently in Gbit/s" {
  let cases : Array[(Json, String, String)] = [
    ({ "CapableSpeedGbs": 22.5, "NegotiatedSpeedGbs": 12 }, "22.5", "12"),
    ({ "NegotiatedSpeedGbs": 1.5 }, "missing", "1.5"),
    ({ "CapableSpeedGbs": null, "NegotiatedSpeedGbs": 0 }, "null", "0"),
    ({ "CapableSpeedGbs": 6 }, "6", "missing"),
    ({ "CapableSpeedGbs": 0, "NegotiatedSpeedGbs": null }, "0", "null"),
    ({ "Protocol": "SAS" }, "missing", "missing"),
  ]
  for (body, capable, negotiated) in cases {
    let drive = @moonredfish.parse_resource("/redfish/v1/Drives/demo", body).drive()
    assert_eq(drive_speed_text(drive.capable_speed_gbps()), capable)
    assert_eq(drive_speed_text(drive.negotiated_speed_gbps()), negotiated)
  }
}

///|
test "invalid drive speed leaves the other reading and existing inventory accessible" {
  let drive = @moonredfish.parse_resource("/redfish/v1/Drives/demo", {
    "CapacityBytes": 4096,
    "CapableSpeedGbs": "12",
    "NegotiatedSpeedGbs": 6,
  }).drive()
  assert_eq(drive.capacity_bytes.value(), Some(4096.0))
  assert_eq(drive.negotiated_speed_gbps().value(), Some(6.0))
  try drive.capable_speed_gbps() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a numeric capable speed")
  }
  let drive = @moonredfish.parse_resource("/redfish/v1/Drives/demo", {
    "CapableSpeedGbs": 12,
    "NegotiatedSpeedGbs": false,
  }).drive()
  assert_eq(drive.capable_speed_gbps().value(), Some(12.0))
  try drive.negotiated_speed_gbps() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a numeric negotiated speed")
  }
}
