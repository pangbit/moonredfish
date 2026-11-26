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

///|
test "drive and slot form factors and reported RPM stay independent" {
  let uri = "/redfish/v1/Drives/demo"
  let disk = @moonredfish.parse_resource(uri, {
    "DriveFormFactor": "Drive2_5", "SlotFormFactor": "Drive3_5", "RotationSpeedRPM": 7200.5,
  }).drive()
  assert_true(disk.drive_form_factor() is Value("Drive2_5"))
  assert_true(disk.slot_form_factor() is Value("Drive3_5"))
  assert_true(disk.rotation_speed_rpm() is Value(7200.5))
  let sparse = @moonredfish.parse_resource(uri, {
    "DriveFormFactor": null, "SlotFormFactor": "FutureSlot", "MediaType": "SSD",
  }).drive()
  assert_true(sparse.drive_form_factor() is Null && sparse.slot_form_factor() is Value("FutureSlot"))
  assert_true(sparse.rotation_speed_rpm() is Missing)
  let stopped = @moonredfish.parse_resource(uri, {
    "DriveFormFactor": "FutureModule", "SlotFormFactor": null, "RotationSpeedRPM": 0,
  }).drive()
  assert_true(stopped.drive_form_factor() is Value("FutureModule") && stopped.slot_form_factor() is Null)
  assert_true(stopped.rotation_speed_rpm() is Value(0.0))
  let unknown = @moonredfish.parse_resource(uri, { "MediaType": "HDD", "RotationSpeedRPM": null }).drive()
  assert_true(unknown.drive_form_factor() is Missing && unknown.slot_form_factor() is Missing)
  assert_true(unknown.rotation_speed_rpm() is Null)
}

///|
test "drive reports its current protocol, slot protocols, and multipath independently" {
  let uri = "/redfish/v1/Drives/demo"
  let d = @moonredfish.parse_resource(uri, {
    "Protocol": "SAS", "SlotCapableProtocols": ["SATA", null, "SAS", "SATA", "FutureFabric"],
    "Multipath": false,
  }).drive()
  assert_true(d.protocol is Value("SAS"))
  assert_true(d.slot_capable_protocols() is Value([Value("SATA"), Null, Value("SAS"), Value("SATA"), Value("FutureFabric")]))
  assert_true(d.multipath() is Value(false))
  let empty = @moonredfish.parse_resource(uri, {
    "SlotCapableProtocols": [], "Multipath": true,
  }).drive()
  assert_true(empty.protocol is Missing && empty.slot_capable_protocols() is Value([]))
  assert_true(empty.multipath() is Value(true))
  let missing = @moonredfish.parse_resource(uri, { "Protocol": "NVMe" }).drive()
  assert_true(missing.slot_capable_protocols() is Missing && missing.multipath() is Missing)
  let unset = @moonredfish.parse_resource(uri, {
    "SlotCapableProtocols": null, "Multipath": null,
  }).drive()
  assert_true(unset.slot_capable_protocols() is Null && unset.multipath() is Null)
}
