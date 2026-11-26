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

///|
test "drive asset and version strings preserve independent reported values" {
  let uri = "/redfish/v1/Drives/demo"
  let d = parse_resource(uri, {
    "AssetTag": " 0007-DEMO ", "SKU": "0003-SKU",
    "PartNumber": "0004-PN", "SparePartNumber": "0005-SP", "SerialNumber": "0006-SYN",
    "Revision": "REV-01", "FirmwareVersion": "0008-FW.a", "HardwareVersion": "0009-HW.C",
  }).drive()
  assert_true(d.asset_tag() is Value(" 0007-DEMO "))
  assert_true(d.sku() is Value("0003-SKU"))
  assert_true(d.part_number is Value("0004-PN"))
  assert_true(d.spare_part_number() is Value("0005-SP"))
  assert_true(d.serial_number is Value("0006-SYN"))
  assert_true(d.revision is Value("REV-01"))
  assert_true(d.firmware_version() is Value("0008-FW.a"))
  assert_true(d.hardware_version() is Value("0009-HW.C"))
}

///|
test "drive descriptions retain empty null and missing without copying adjacent fields" {
  let uri = "/redfish/v1/Drives/demo"
  let fallback = parse_resource(uri, {
    "PartNumber": "0004-PN", "SerialNumber": "0006-SYN", "Revision": "REV-01",
  }).drive()
  for field in [fallback.asset_tag(), fallback.sku(), fallback.spare_part_number(),
                fallback.firmware_version(), fallback.hardware_version()] {
    assert_true(field is Missing)
  }
  let partial = parse_resource(uri, {
    "AssetTag": "", "SKU": null, "SparePartNumber": "", "FirmwareVersion": null,
    "PartNumber": "0004-PN", "Revision": "REV-01",
  }).drive()
  assert_true(partial.asset_tag() is Value("") && partial.sku() is Null)
  assert_true(partial.spare_part_number() is Value("") && partial.firmware_version() is Null)
  assert_true(partial.hardware_version() is Missing)
}
