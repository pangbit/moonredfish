///|
test "endpoint identifiers come from the reporting endpoint only" {
  let base = "/redfish/v1/StorageServices/site/Endpoints/"
  let uuid = "00000000-0000-4000-8000-00000000aB09"
  let shared : Json = {
    "DurableName": Json::string(uuid),
    "DurableNameFormat": "UUID",
  }
  let label : Json = {
    "DurableName": " Port 009 ",
    "DurableNameFormat": "VendorLabel",
  }
  let first = parse_resource(base + "E9", {
    "Identifiers": [shared, label, shared],
  }).endpoint()
  let next = parse_resource(base + "E7", { "Identifiers": [shared] }).endpoint()
  guard first.identifiers() is Value([Value(a), Value(b), Value(c)]) &&
    next.identifiers() is Value([Value(d)]) else {
    fail("expected both endpoint identifier lists")
  }
  assert_eq([first.uri, next.uri], [base + "E9", base + "E7"])
  for row in [a, c, d] {
    assert_true(
      row.durable_name is Value(text) &&
      text == uuid &&
      row.durable_name_format is Value("UUID"),
    )
  }
  assert_true(
    b.durable_name is Value(" Port 009 ") &&
    b.durable_name_format is Value("VendorLabel"),
  )
  let nested = parse_resource(base + "E3", {
    "ConnectedEntities": [{ "Identifiers": [shared] }],
  }).endpoint()
  assert_true(nested.identifiers() is Missing)
}

///|
test "endpoint identifiers preserve missing null empty and individual row states" {
  let path = "/redfish/v1/StorageServices/site/Endpoints/E9"
  assert_true(
    parse_resource(path, { "Identifiers": null }).endpoint().identifiers()
    is Null,
  )
  assert_true(
    parse_resource(path, { "Identifiers": [] }).endpoint().identifiers()
    is Value([]),
  )
  let endpoint = parse_resource(path, {
    "Identifiers": [null, { "DurableName": null }, { "DurableNameFormat": "" }],
  }).endpoint()
  guard endpoint.identifiers() is Value([Null, Value(name), Value(format)]) else {
    fail("expected three saved rows")
  }
  assert_true(name.durable_name is Null && name.durable_name_format is Missing)
  assert_true(
    format.durable_name is Missing && format.durable_name_format is Value(""),
  )
  let partial = parse_resource(path, {
    "EndpointProtocol": "SAS",
    "Identifiers": "unavailable",
  }).endpoint()
  assert_true(partial.endpoint_protocol is Value("SAS"))
  try partial.identifiers() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an invalid identifiers array")
  }
}
