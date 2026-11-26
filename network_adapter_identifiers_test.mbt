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

///|
test "saved adapter SKU and LLDP flag keep their root values" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
  let adapter = @moonredfish.parse_resource(uri, {
    "SKU": "00-A07 ", "PartNumber": "other-part", "LLDPEnabled": false,
  }).network_adapter()
  assert_true(adapter.sku() is Value("00-A07 ") && adapter.lldp_enabled() is Value(false))
  let enabled = @moonredfish.parse_resource(uri, { "SKU": "", "LLDPEnabled": true }).network_adapter()
  assert_true(enabled.sku() is Value("") && enabled.lldp_enabled() is Value(true))
}

///|
test "saved adapter SKU and LLDP flag retain null and missing independently" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/B"
  let no_flag = @moonredfish.parse_resource(uri, { "SKU": null }).network_adapter()
  assert_true(no_flag.sku() is Null && no_flag.lldp_enabled() is Missing)
  let no_sku = @moonredfish.parse_resource(uri, { "LLDPEnabled": null, "PartNumber": "0004" }).network_adapter()
  assert_true(no_sku.sku() is Missing && no_sku.lldp_enabled() is Null)
}
