///|
test "standalone fan and power supply locations retain declared field states" {
  let path = "/redfish/v1/Chassis/rack"
  let missing = parse_resource(path, {})
  let unset = parse_resource(path, { "Location": null })
  assert_true(
    missing.fan().location() is Missing &&
    missing.power_supply().location() is Missing,
  )
  assert_true(
    unset.fan().location() is Null && unset.power_supply().location() is Null,
  )
  let empty = parse_resource(path, { "Location": {} })
  for location in [empty.fan().location(), empty.power_supply().location()] {
    guard location is Value(part) else {
      fail("expected a reported empty location")
    }
    assert_true(
      part.service_label is Missing && part.part_location_context is Missing,
    )
  }
  let supply = parse_resource(path, {
    "Status": { "State": "Absent" },
    "Location": {
      "PartLocation": { "ServiceLabel": " PSU 1 " },
      "PartLocationContext": "Rear cage",
    },
  }).power_supply()
  guard supply.location() is Value(bay) && supply.status is Value(status) else {
    fail("expected an identified bay and reported state")
  }
  assert_true(
    status.state is Value("Absent") &&
    bay.service_label is Value(" PSU 1 ") &&
    bay.part_location_context is Value("Rear cage"),
  )
}

///|
test "embedded components read only their member location" {
  let parent_location : Json = {
    "PartLocation": { "ServiceLabel": "RACK-4" },
    "PartLocationContext": "Room 4",
  }
  let power = parse_resource("/redfish/v1/Chassis/rack/Power", {
    "Location": parent_location,
    "PowerSupplies": [
      {
        "MemberId": "1",
        "Location": { "PartLocation": null, "PartLocationContext": "" },
      },
      { "MemberId": "2" },
    ],
  }).power()
  let thermal = parse_resource("/redfish/v1/Chassis/rack/Thermal", {
    "Location": parent_location,
    "Fans": [
      {
        "MemberId": "1",
        "Location": {
          "PartLocation": { "ServiceLabel": "" },
          "PartLocationContext": null,
        },
      },
      { "MemberId": "2", "Location": null },
    ],
  }).thermal()
  guard power.power_supplies is Value([psu, missing]) &&
    thermal.fans is Value([fan, unset]) else {
    fail("expected two old-format members per resource")
  }
  guard psu.location() is Value(p) && fan.location() is Value(f) else {
    fail("expected each member's own location")
  }
  assert_true(p.service_label is Null && p.part_location_context is Value(""))
  assert_true(f.service_label is Value("") && f.part_location_context is Null)
  assert_true(missing.location() is Missing && unset.location() is Null)
}
