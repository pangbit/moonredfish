///|
test "network adapters read only their own identifiers and preserve row order" {
  let path = "/redfish/v1/Chassis/enclosure/NetworkAdapters/io"
  let shared : Json = {
    "DurableName": "00000000-0000-4000-8000-00000000aB17",
    "DurableNameFormat": "UUID",
  }
  let other : Json = {
    "DurableName": "50000000000000aB",
    "DurableNameFormat": "NAA",
  }
  let adapter = @moonredfish.parse_resource(path, {
    "Identifiers": [shared, other, shared],
  }).network_adapter()
  guard adapter.identifiers()
    is Value([Value(first), Value(second), Value(last)]) else {
    fail("expected three adapter identifiers")
  }
  for row in [first, last] {
    assert_true(
      row.durable_name is Value("00000000-0000-4000-8000-00000000aB17") &&
      row.durable_name_format is Value("UUID"),
    )
  }
  assert_true(
    second.durable_name is Value("50000000000000aB") &&
    second.durable_name_format is Value("NAA"),
  )
  let basic = @moonredfish.parse_resource(path, {
    "Controllers": [{ "Identifiers": [shared] }],
    "Ports": { "@odata.id": Json::string(path + "/Ports") },
  }).network_adapter()
  assert_true(basic.identifiers() is Missing)
}

///|
test "network adapter identifier arrays and fields preserve their presence" {
  let path = "/redfish/v1/Chassis/enclosure/NetworkAdapters/io"
  assert_true(
    @moonredfish.parse_resource(path, { "Identifiers": null })
    .network_adapter()
    .identifiers()
    is Null,
  )
  assert_true(
    @moonredfish.parse_resource(path, { "Identifiers": [] })
    .network_adapter()
    .identifiers()
    is Value([]),
  )
  let adapter = @moonredfish.parse_resource(path, {
    "Identifiers": [
      null,
      { "DurableName": null },
      { "DurableName": "  demo  ", "DurableNameFormat": "" },
    ],
  }).network_adapter()
  guard adapter.identifiers() is Value([Null, Value(partial), Value(raw)]) else {
    fail("expected nullable identifier rows")
  }
  assert_true(
    partial.durable_name is Null && partial.durable_name_format is Missing,
  )
  assert_true(
    raw.durable_name is Value("  demo  ") &&
    raw.durable_name_format is Value(""),
  )
}
