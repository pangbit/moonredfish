///|
test "connected entity roles and identifiers stay with their own inline row" {
  let path = "/redfish/v1/StorageServices/site/Endpoints/E9"
  let id : Json = { "DurableName": "0088", "DurableNameFormat": "NSID" }
  let owner : Json = {
    "DurableName": "owner",
    "DurableNameFormat": "VendorLabel",
  }
  let endpoint = parse_resource(path, {
    "Identifiers": [owner],
    "ConnectedEntities": [
      {
        "EntityRole": "Target",
        "Identifiers": [id, id],
        "EntityLink": { "@odata.id": "/redfish/v1/Drives/uncollected" },
      },
      { "EntityRole": "Initiator", "Identifiers": [id] },
      { "EntityType": "Drive" },
    ],
  }).endpoint()
  guard endpoint.connected_entities()
    is Value([Value(target), Value(initiator), Value(other)]) else {
    fail("expected three inline entity records")
  }
  assert_true(
    target.entity_role is Value("Target") &&
    initiator.entity_role is Value("Initiator"),
  )
  guard target.identifiers is Value([Value(a), Value(b)]) &&
    initiator.identifiers is Value([Value(c)]) else {
    fail("expected each entity's own identifiers")
  }
  for row in [a, b, c] {
    assert_true(
      row.durable_name is Value("0088") &&
      row.durable_name_format is Value("NSID"),
    )
  }
  assert_true(other.entity_role is Missing && other.identifiers is Missing)
  guard endpoint.identifiers() is Value([Value(top)]) else {
    fail("expected the endpoint identifier")
  }
  assert_true(top.durable_name is Value("owner"))
}

///|
test "connected entity and identifier declarations preserve missing null and empty values" {
  let path = "/redfish/v1/StorageServices/site/Endpoints/E3"
  assert_true(
    parse_resource(path, {}).endpoint().connected_entities() is Missing,
  )
  assert_true(
    parse_resource(path, { "ConnectedEntities": null })
    .endpoint()
    .connected_entities()
    is Null,
  )
  assert_true(
    parse_resource(path, { "ConnectedEntities": [] })
    .endpoint()
    .connected_entities()
    is Value([]),
  )
  let e = parse_resource(path, {
    "ConnectedEntities": [
      null,
      { "EntityRole": null, "Identifiers": null },
      { "EntityRole": "Both", "Identifiers": [] },
      {
        "EntityRole": "VendorRole",
        "Identifiers": [null, { "DurableName": null, "DurableNameFormat": "" }],
      },
    ],
  }).endpoint()
  guard e.connected_entities()
    is Value([Null, Value(unset), Value(empty), Value(vendor)]) else {
    fail("expected distinct entity row states")
  }
  assert_true(unset.entity_role is Null && unset.identifiers is Null)
  assert_true(
    empty.entity_role is Value("Both") && empty.identifiers is Value([]),
  )
  assert_true(vendor.entity_role is Value("VendorRole"))
  guard vendor.identifiers is Value([Null, Value(name)]) else {
    fail("expected the two identifier rows")
  }
  assert_true(
    name.durable_name is Null && name.durable_name_format is Value(""),
  )
}
