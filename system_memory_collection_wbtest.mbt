///|
fn dimm_inventory_fixture(
  requests : Array[String],
) -> Client raise RedfishError {
  let system = "/redfish/v1/Systems/demo"
  let page = system + "/Memory"
  let next = page + "?$skip=2"
  let owner : Json = {
    "Id": "demo",
    "Memory": { "@odata.id": @json.to_json(page) },
  }
  let first_page : Json = {
    "Members": [
      { "@odata.id": @json.to_json(page + "/B") },
      { "@odata.id": @json.to_json(page + "/missing") },
    ],
    "Members@odata.nextLink": @json.to_json(next),
  }
  let second_page : Json = {
    "Members": [{ "@odata.id": @json.to_json(page + "/A") }],
  }
  drive_volume_fixture(
    Map([
      (system, (200, owner.stringify())),
      (page, (200, first_page.stringify())),
      (next, (200, second_page.stringify())),
      (
        page + "/B",
        (
          200, "{\"Id\":\"B\",\"DeviceLocator\":\"DIMM B1\",\"CapacityMiB\":32768,\"OperatingSpeedMhz\":3200,\"Status\":{\"Health\":\"OK\"}}",
        ),
      ),
      (page + "/missing", (404, "{}")),
      (
        page + "/A",
        (
          200, "{\"Id\":\"A\",\"DeviceLocator\":\"DIMM A1\",\"CapacityMiB\":16384,\"OperatingSpeedMhz\":2933,\"Status\":{\"Health\":\"Warning\"}}",
        ),
      ),
    ]),
    requests,
  )
}

///|
async test "strict system memory stops at the first unreadable DIMM" {
  let requests = []
  let client = dimm_inventory_fixture(requests)
  let system = "/redfish/v1/Systems/demo"
  let page = system + "/Memory"
  let owner = client.get(system)
  try client.memory(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the existing strict reader to stop")
  }
  assert_eq(requests, [
    system,
    page,
    page + "?$skip=2",
    page + "/B",
    page + "/missing",
  ])
}

///|
async test "system memory retains readable slots across pages with a missing DIMM" {
  let system = "/redfish/v1/Systems/demo"
  let page = system + "/Memory"
  let requests = []
  let client = dimm_inventory_fixture(requests)
  let result = client.get(system).system_info().memory(client)
  guard result.items is Value([first, last]) else {
    fail("expected two readable DIMMs")
  }
  for
    (m, id, slot, size, speed, health) in [
      (first, "B", "DIMM B1", 32768.0, 3200.0, "OK"),
      (last, "A", "DIMM A1", 16384.0, 2933.0, "Warning"),
    ] {
    assert_eq(m.resource.uri, page + "/" + id)
    assert_eq(m.device_locator.value(), Some(slot))
    assert_eq(m.capacity_mib.value(), Some(size))
    assert_eq(m.operating_speed_mhz.value(), Some(speed))
    guard m.status is Value(status) else { fail("missing DIMM status") }
    assert_eq(status.health.value(), Some(health))
  }
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(page + "/missing") is Some(HttpStatus(404)))
  assert_eq(requests, [
    system,
    page,
    page + "?$skip=2",
    page + "/B",
    page + "/missing",
    page + "/A",
  ])
}

///|
async test "unadvertised memory needs no GET and an empty memory collection needs only its page" {
  let system = "/redfish/v1/Systems/demo"
  let page = system + "/Memory"
  let requests = []
  let client = drive_volume_fixture(
    Map([(page, (200, "{\"Members\":[]}"))]),
    requests,
  )
  let owner = parse_resource(system, {}).system_info()
  let absent = owner.memory(client)
  assert_true(absent.items is Null)
  assert_true(absent.failures.is_empty())
  assert_true(requests.is_empty())
  let empty = parse_resource(system, {
      "Memory": { "@odata.id": @json.to_json(page) },
    })
    .system_info()
    .memory(client)
  assert_true(empty.items is Null)
  assert_true(empty.failures.is_empty())
  assert_eq(requests, [page])
}
