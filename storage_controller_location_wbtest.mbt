///|
test "controller identifiers and location preserve the reported strings" {
  let path = "/redfish/v1/Storage/array/Controllers/A"
  let id : Json = { "DurableName": "0007", "DurableNameFormat": "NSID" }
  let controller = parse_resource(path, {
    "Identifiers": [
      id,
      { "DurableName": " Controller A ", "DurableNameFormat": "VendorLabel" },
      id,
    ],
    "Location": {
      "PartLocationContext": "Drawer 02",
      "PartLocation": { "ServiceLabel": " BAY 01 " },
    },
  }).storage_controller()
  guard controller.identifiers() is Value([Value(a), Value(label), Value(b)]) else {
    fail("expected three identifiers")
  }
  for row in [a, b] {
    assert_true(
      row.durable_name is Value("0007") &&
      row.durable_name_format is Value("NSID"),
    )
  }
  assert_true(
    label.durable_name is Value(" Controller A ") &&
    label.durable_name_format is Value("VendorLabel"),
  )
  guard controller.location() is Value(loc) else {
    fail("expected the controller location")
  }
  assert_true(
    loc.service_label is Value(" BAY 01 ") &&
    loc.part_location_context is Value("Drawer 02"),
  )
}

///|
test "controller location and identifiers retain independent field presence" {
  let path = "/redfish/v1/Storage/array/Controllers/B"
  let missing = parse_resource(path, { "Id": "B" }).storage_controller()
  assert_true(missing.location() is Missing && missing.identifiers() is Missing)
  let unset = parse_resource(path, { "Location": null, "Identifiers": null }).storage_controller()
  assert_true(unset.location() is Null && unset.identifiers() is Null)
  let empty = parse_resource(path, { "Location": {}, "Identifiers": [] }).storage_controller()
  guard empty.location() is Value(loc) else {
    fail("expected the empty location object")
  }
  assert_true(
    loc.service_label is Missing &&
    loc.part_location_context is Missing &&
    empty.identifiers() is Value([]),
  )
  let some = parse_resource(path, {
    "Location": { "PartLocation": null, "PartLocationContext": "" },
    "Identifiers": [null, { "DurableName": null }],
  }).storage_controller()
  guard some.location() is Value(part) &&
    some.identifiers() is Value([Null, Value(id)]) else {
    fail("expected the declared field states")
  }
  assert_true(
    part.service_label is Null && part.part_location_context is Value(""),
  )
  assert_true(id.durable_name is Null && id.durable_name_format is Missing)
  let label = parse_resource(path, {
    "Location": {
      "PartLocation": { "ServiceLabel": "" },
      "PartLocationContext": null,
    },
  }).storage_controller()
  guard label.location() is Value(part) else {
    fail("expected a reported empty label")
  }
  assert_true(
    part.service_label is Value("") && part.part_location_context is Null,
  )
}
