///|
test "drive identifiers stay with the reporting asset and retain their text and order" {
  let nsid : Json = { "DurableName": "0007", "DurableNameFormat": "NSID" }
  let vendor : Json = {
    "DurableName": " Demo/Slot-B ",
    "DurableNameFormat": "VendorLabel",
  }
  let prefix = "/redfish/v1/Drives/"
  let b = parse_resource(prefix + "B", { "Identifiers": [nsid, vendor, nsid] }).drive()
  let a = parse_resource(prefix + "A", { "Identifiers": [nsid] }).drive()
  guard b.identifiers() is Value([Value(first), Value(second), Value(last)]) &&
    a.identifiers() is Value([Value(shared)]) else {
    fail("expected independent drive identifier lists")
  }
  for row in [first, last, shared] {
    assert_true(
      row.durable_name is Value("0007") &&
      row.durable_name_format is Value("NSID"),
    )
  }
  assert_true(
    second.durable_name is Value(" Demo/Slot-B ") &&
    second.durable_name_format is Value("VendorLabel"),
  )
  assert_eq([b.resource.uri, a.resource.uri], [prefix + "B", prefix + "A"])
}

///|
test "drive identifiers preserve the presence of the array, rows and reported strings" {
  let path = "/redfish/v1/Drives/L"
  assert_true(parse_resource(path, {}).drive().identifiers() is Missing)
  assert_true(
    parse_resource(path, { "Identifiers": null }).drive().identifiers() is Null,
  )
  assert_true(
    parse_resource(path, { "Identifiers": [] }).drive().identifiers()
    is Value([]),
  )
  let drive = parse_resource(path, {
    "Identifiers": [null, { "DurableName": null }, { "DurableNameFormat": "" }],
  }).drive()
  guard drive.identifiers() is Value([Null, Value(name), Value(format)]) else {
    fail("expected three reported rows")
  }
  assert_true(name.durable_name is Null && name.durable_name_format is Missing)
  assert_true(
    format.durable_name is Missing && format.durable_name_format is Value(""),
  )
}
