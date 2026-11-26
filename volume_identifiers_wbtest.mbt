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
