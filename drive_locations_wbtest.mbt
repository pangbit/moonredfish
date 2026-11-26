///|
test "drive legacy locations and physical location are independent reports" {
  let path = "/redfish/v1/Drives/B"
  let legacy : Json = {
    "PartLocationContext": "Legacy drawer",
    "PartLocation": { "ServiceLabel": "B-2" },
  }
  let physical : Json = {
    "PartLocationContext": "Drawer B",
    "PartLocation": { "ServiceLabel": " BAY B " },
  }
  let drive = parse_resource(path, {
    "Location": [legacy, { "PartLocation": { "ServiceLabel": "B-1" } }, legacy],
    "PhysicalLocation": physical,
  }).drive()
  guard drive.locations() is Value([Value(a), Value(b), Value(c)]) &&
    drive.physical_location() is Value(current) else {
    fail("expected both declarations")
  }
  for old in [a, c] {
    assert_true(
      old.service_label is Value("B-2") &&
      old.part_location_context is Value("Legacy drawer"),
    )
  }
  assert_true(
    b.service_label is Value("B-1") && b.part_location_context is Missing,
  )
  assert_true(
    current.service_label is Value(" BAY B ") &&
    current.part_location_context is Value("Drawer B"),
  )
  let legacy_only = parse_resource(path, { "Location": [legacy] }).drive()
  let modern_only = parse_resource(path, { "PhysicalLocation": physical }).drive()
  assert_true(
    legacy_only.physical_location() is Missing &&
    modern_only.locations() is Missing,
  )
  let wrong_old = parse_resource(path, {
    "Location": legacy,
    "PhysicalLocation": physical,
  }).drive()
  guard wrong_old.physical_location() is Value(modern) else {
    fail("expected independent physical location")
  }
  assert_true(modern.service_label is Value(" BAY B "))
  try wrong_old.locations() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an array for Location")
  }
  let wrong_new = parse_resource(path, {
    "Location": [legacy],
    "PhysicalLocation": [physical],
  }).drive()
  assert_true(wrong_new.locations() is Value([Value(_)]))
  try wrong_new.physical_location() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an object for PhysicalLocation")
  }
}

///|
test "drive locations preserve undeclared null empty and per-row states" {
  let path = "/redfish/v1/Drives/B"
  let missing = parse_resource(path, {}).drive()
  let unset = parse_resource(path, {
    "Location": null,
    "PhysicalLocation": null,
  }).drive()
  let empty = parse_resource(path, { "Location": [], "PhysicalLocation": {} }).drive()
  assert_true(
    missing.locations() is Missing && missing.physical_location() is Missing,
  )
  assert_true(unset.locations() is Null && unset.physical_location() is Null)
  assert_true(empty.locations() is Value([]))
  guard empty.physical_location() is Value(loc) else {
    fail("expected a declared empty object")
  }
  assert_true(
    loc.service_label is Missing && loc.part_location_context is Missing,
  )
  let rows = parse_resource(path, {
    "Location": [null, {}, { "PartLocation": null, "PartLocationContext": "" }],
    "PhysicalLocation": {
      "PartLocation": { "ServiceLabel": "" },
      "PartLocationContext": null,
    },
  }).drive()
  guard rows.locations() is Value([Null, Value(absent), Value(n)]) &&
    rows.physical_location() is Value(p) else {
    fail("expected declared row states")
  }
  assert_true(
    absent.service_label is Missing && absent.part_location_context is Missing,
  )
  assert_true(n.service_label is Null && n.part_location_context is Value(""))
  assert_true(p.service_label is Value("") && p.part_location_context is Null)
}
