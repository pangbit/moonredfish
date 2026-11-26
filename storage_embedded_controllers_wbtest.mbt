///|
async test "a v1.12 shelf reports two embedded controllers without a collection" {
  let shelf = "/redfish/v1/Storage/shelf"
  let body : Json = {
    "@odata.type": "#Storage.v1_12_0.Storage",
    "Id": "shelf",
    "StorageControllers": [
      { "MemberId": "007", "Model": "Shelf B", "FirmwareVersion": "02.01" },
      { "MemberId": "02", "Model": "Shelf A", "FirmwareVersion": "01.08" },
    ],
  }
  let requests = []
  let client = drive_volume_fixture(Map([(shelf, (200, body.stringify()))]), requests)
  let storage = client.get(shelf).storage()
  guard storage.embedded_controllers() is Value([Value(first), Value(second)]) else {
    fail("expected two embedded controller rows")
  }
  assert_true(first.member_id is Value("007") && second.member_id is Value("02"))
  assert_true(first.model is Value("Shelf B") && second.model is Value("Shelf A"))
  assert_true(first.firmware_version is Value("02.01"))
  assert_true(second.firmware_version is Value("01.08"))
  let linked = storage.controllers(client)
  assert_true(linked.items is Null)
  assert_true(linked.failures.is_empty())
  assert_eq(requests, [shelf])
}

///|
test "embedded controllers preserve absent, null and empty values" {
  let shelf = "/redfish/v1/Storage/shelf"
  let read = (body : Json) => parse_resource(shelf, body).storage().embedded_controllers()
  assert_true(read({ "StorageControllers@odata.count": 2 }) is Missing)
  assert_true(read({ "StorageControllers": null }) is Null)
  assert_true(read({ "StorageControllers": [] }) is Value([]))
  guard read({
    "StorageControllers": [
      { "MemberId": "", "Model": null },
      null,
      { "FirmwareVersion": "" },
    ],
  }) is Value([Value(first), Null, Value(last)]) else {
    fail("expected two objects with an explicit null between them")
  }
  assert_true(first.member_id is Value("") && first.model is Null)
  assert_true(first.firmware_version is Missing)
  assert_true(last.member_id is Missing && last.model is Missing)
  assert_true(last.firmware_version is Value(""))
}

///|
async test "embedded and linked controller declarations can coexist" {
  let shelf = "/redfish/v1/Storage/shelf"
  let modules = shelf + "/Modules"
  let linked_uri = modules + "/separate"
  let link = (uri : String) => ({ "@odata.id": Json::string(uri) } : Json)
  let storage = parse_resource(shelf, {
    "StorageControllers": [{ "MemberId": "007", "Model": "Embedded" }],
    "Controllers": link(modules),
  }).storage()
  let page : Json = { "Members": [link(linked_uri)] }
  let requests = []
  let client = drive_volume_fixture(
    Map([
      (modules, (200, page.stringify())),
      (linked_uri, (200, "{\"Id\":\"007\",\"Model\":\"Linked\"}")),
    ]),
    requests,
  )
  guard storage.embedded_controllers() is Value([Value(row)]) else {
    fail("expected only the embedded row")
  }
  assert_true(row.member_id is Value("007") && row.model is Value("Embedded"))
  assert_eq(requests, [])
  let linked = storage.controllers(client)
  guard linked.items is Value([unit]) else { fail("expected one linked controller") }
  assert_true(linked.failures.is_empty())
  assert_true(unit.model is Value("Linked"))
  assert_eq(unit.resource.uri, linked_uri)
  assert_eq(requests, [modules, linked_uri])
}
