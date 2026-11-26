///|
test "volume identifiers retain their reported text, format and order" {
  let uuid = "00000000-0000-4000-8000-00000000aBcD"
  let id : Json = {
    "DurableName": Json::string(uuid),
    "DurableNameFormat": "UUID",
  }
  let nsid : Json = { "DurableName": "0007", "DurableNameFormat": "NSID" }
  let vendor : Json = {
    "DurableName": " Demo/Slot-A ",
    "DurableNameFormat": "VendorLabel",
  }
  let base = "/redfish/v1/Storage/array/Disks/"
  let first = parse_resource(base + "73", {
    "Id": "73",
    "Identifiers": [id, nsid, id, vendor],
  }).volume()
  let second = parse_resource(base + "41", { "Id": "41", "Identifiers": [nsid] }).volume()
  guard first.identifiers() is Value([Value(a), Value(b), Value(c), Value(d)]) else {
    fail("expected four identifiers on volume 73")
  }
  guard second.identifiers() is Value([Value(shared)]) else {
    fail("expected one identifier on volume 41")
  }
  assert_eq([a.durable_name.value(), c.durable_name.value()], [
    Some(uuid),
    Some(uuid),
  ])
  assert_true(
    a.durable_name_format is Value("UUID") &&
    c.durable_name_format is Value("UUID"),
  )
  assert_true(
    b.durable_name is Value("0007") && b.durable_name_format is Value("NSID"),
  )
  assert_true(
    d.durable_name is Value(" Demo/Slot-A ") &&
    d.durable_name_format is Value("VendorLabel"),
  )
  assert_eq(shared.durable_name.value(), b.durable_name.value())
  assert_eq(shared.durable_name_format.value(), b.durable_name_format.value())
  assert_eq([first.resource.uri, second.resource.uri], [
    base + "73",
    base + "41",
  ])
}

///|
test "identifier declarations, null rows and the two string fields retain their own presence" {
  let path = "/redfish/v1/Storage/array/Disks/09"
  assert_true(
    parse_resource(path, { "Id": "09" }).volume().identifiers() is Missing,
  )
  assert_true(
    parse_resource(path, { "Identifiers": null }).volume().identifiers() is Null,
  )
  assert_true(
    parse_resource(path, { "Identifiers": [] }).volume().identifiers()
    is Value([]),
  )
  let volume = parse_resource(path, {
    "Identifiers": [
      null,
      {},
      { "DurableName": null, "DurableNameFormat": "" },
      { "DurableName": "", "DurableNameFormat": null },
    ],
  }).volume()
  guard volume.identifiers() is Value([Null, Value(absent), Value(a), Value(b)]) else {
    fail("expected the reported row states")
  }
  assert_true(
    absent.durable_name is Missing && absent.durable_name_format is Missing,
  )
  assert_true(a.durable_name is Null && a.durable_name_format is Value(""))
  assert_true(b.durable_name is Value("") && b.durable_name_format is Null)
}

///|
test "storage identifiers belong to the subsystem and retain ordered nullable rows" {
  let path = "/redfish/v1/Storage/demo"
  let id : Json = {
    "DurableName": "00000000-0000-4000-8000-00000000aB01",
    "DurableNameFormat": "UUID",
  }
  let subsystem = parse_resource(path, {
    "Identifiers": [
      id, null, { "DurableNameFormat": "FutureFormat" }, id,
      { "DurableName": "", "DurableNameFormat": null },
      { "DurableName": null },
    ],
  }).storage()
  guard subsystem.identifiers()
    is Value([Value(first), Null, Value(format_only), Value(repeat), Value(blank), Value(unset)]) else {
    fail("expected the six declared identifier rows in order")
  }
  for row in [first, repeat] {
    assert_true(row.durable_name is Value("00000000-0000-4000-8000-00000000aB01"))
    assert_true(row.durable_name_format is Value("UUID"))
  }
  assert_true(format_only.durable_name is Missing && format_only.durable_name_format is Value("FutureFormat"))
  assert_true(blank.durable_name is Value("") && blank.durable_name_format is Null)
  assert_true(unset.durable_name is Null && unset.durable_name_format is Missing)
  let other = parse_resource(path, {
    "Id": "subsystem-record",
    "StorageControllers": [{ "MemberId": "one", "Identifiers": [id] }],
  }).storage()
  assert_true(other.identifiers() is Missing)
  assert_true(parse_resource(path, { "Identifiers": null }).storage().identifiers() is Null)
  assert_true(parse_resource(path, { "Identifiers": [] }).storage().identifiers() is Value([]))
}
