///|
async test "chassis drive collection takes precedence even when empty or unreadable" {
  let owner = "/redfish/v1/Chassis/shelf"
  let page = owner + "/Bays"
  let next = page + "?page=2"
  let base = "/redfish/v1/Drives/"
  let b = base + "B"
  let missing = base + "missing"
  let a = base + "A"
  let old = base + "L"
  let requests = []
  let first : Json = {
    "Members": [
      { "@odata.id": @json.to_json(b) },
      { "@odata.id": @json.to_json(missing) },
    ],
    "Members@odata.nextLink": @json.to_json(next),
  }
  let second : Json = { "Members": [{ "@odata.id": @json.to_json(a) }] }
  let replies = Map([
    (page, (200, first.stringify())),
    (next, (200, second.stringify())),
    (b, (200, "{\"Id\":\"B\"}")),
    (missing, (404, "{}")),
    (a, (200, "{\"Id\":\"A\"}")),
  ])
  let client = drive_volume_fixture(replies, requests)
  let body : Json = {
    "Drives": { "@odata.id": @json.to_json(page), "href": @json.to_json(old) },
    "Links": { "Drives": [{ "@odata.id": @json.to_json(old) }] },
  }
  let chassis = parse_resource(owner, body).chassis_info()
  let result = chassis.drives(client)
  guard result.items is Value(drives) else { fail("expected readable drives") }
  assert_eq(drives.map(drive => drive.resource.id), [Some("B"), Some("A")])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(requests, [page, next, b, missing, a])
  for (code, response) in [(200, "{\"Members\":[]}"), (404, "{}")] {
    requests.clear()
    replies[page] = (code, response)
    let result = chassis.drives(client)
    assert_true(result.items is Null)
    if code == 404 {
      assert_eq(result.failures.length(), 1)
      assert_true(result.failures.get(page) is Some(HttpStatus(404)))
    } else {
      assert_true(result.failures.is_empty())
    }
    assert_eq(requests, [page])
  }
}

///|
async test "chassis drive links preserve readable legacy members and distinguish no declaration" {
  let owner = "/redfish/v1/Chassis/shelf"
  let a = "/redfish/v1/Drives/A"
  let missing = "/redfish/v1/Drives/missing"
  let b = "/redfish/v1/Drives/B"
  let requests = []
  let client = drive_volume_fixture(
    Map([
      (a, (200, "{\"Id\":\"A\"}")),
      (missing, (404, "{}")),
      (b, (200, "{\"Id\":\"B\"}")),
    ]),
    requests,
  )
  let legacy : Json = {
    "Drives": [
      { "@odata.id": @json.to_json(a) },
      { "@odata.id": @json.to_json(missing) },
      { "@odata.id": @json.to_json(b) },
    ],
  }
  let cases : Array[Json] = [
    { "Links": legacy },
    { "Drives": null, "Links": legacy },
    { "Drives": {}, "Links": legacy },
    { "Drives": { "@odata.id": "" }, "Links": legacy },
    { "Drives": { "Id": "unused" }, "Links": legacy },
  ]
  for body in cases {
    requests.clear()
    let result = parse_resource(owner, body).chassis_info().drives(client)
    guard result.items is Value(drives) else { fail("expected legacy drives") }
    assert_eq(drives.map(drive => drive.resource.id), [Some("A"), Some("B")])
    assert_eq(result.failures.length(), 1)
    assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
    assert_eq(requests, [a, missing, b])
  }
  requests.clear()
  let absent : Array[Json] = [
    {},
    { "Links": { "Drives": null } },
    { "Links": { "Drives": [] } },
  ]
  for body in absent {
    let result = parse_resource(owner, body).chassis_info().drives(client)
    assert_true(result.items is Value([]))
    assert_true(result.failures.is_empty())
  }
  assert_true(requests.is_empty())
}
