///|
fn system_storage_snapshot(
  resources : Map[String, Json],
  requests : Array[String],
) -> Client raise RedfishError {
  let snapshot = Client::from_inventory(resources)
  {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      requests.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
}

///|
async test "system storage preserves two-page order around a declared missing subsystem" {
  let system_uri = "/redfish/v1/Systems/node"
  let page = "/redfish/v1/Storage"
  let next = page + "?$skip=2"
  let shelf = page + "/shelf"
  let missing = page + "/unavailable"
  let array = page + "/array"
  let link = (s : String) => ({ "@odata.id": @json.to_json(s) } : Json)
  let drive_path = "/redfish/v1/Chassis/rack/Drives/"
  let requests = []
  let client = system_storage_snapshot(
    Map([
      (
        page,
        {
          "Members": [link(shelf), link(missing)],
          "Members@odata.nextLink": @json.to_json(next),
        },
      ),
      (next, { "Members": [link(array)] }),
      (
        shelf,
        {
          "Id": "shelf",
          "Drives": [
            link(drive_path + "2"),
            link(drive_path + "missing"),
            link(drive_path + "1"),
          ],
        },
      ),
      (array, { "Id": "array", "Volumes": link(array + "/Volumes") }),
      (drive_path + "2", { "Id": "2" }),
      (drive_path + "1", { "Id": "1" }),
    ]),
    requests,
  )
  let system = parse_resource(system_uri, { "Storage": link(page) }).system_info()
  let result = system.storage(client)
  guard result.items is Value([first, last]) else {
    fail("expected both readable subsystems")
  }
  assert_eq([first.resource.uri, last.resource.uri], [shelf, array])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(requests, [page, next, shelf, missing, array])
  requests.clear()
  try client.storage(system.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("strict storage should raise the member error")
  }
  assert_eq(requests, [page, next, shelf, missing])
  requests.clear()
  try client.drives(first.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("strict direct drive read should raise its own member error")
  }
  assert_eq(requests, [drive_path + "2", drive_path + "missing"])
  requests.clear()
  let drives = first.drives(client)
  guard drives.items is Value([disk2, disk1]) else {
    fail("expected both readable drives")
  }
  assert_eq([disk2.resource.uri, disk1.resource.uri], [
    drive_path + "2",
    drive_path + "1",
  ])
  assert_eq(drives.failures.length(), 1)
  assert_true(
    drives.failures.get(drive_path + "missing") is Some(HttpStatus(404)),
  )
  assert_eq(requests, [
    drive_path + "2",
    drive_path + "missing",
    drive_path + "1",
  ])
}

///|
async test "system storage reads an empty collection once and reads nothing for an absent declaration" {
  let system_uri = "/redfish/v1/Systems/node"
  let page = "/redfish/v1/Storage"
  let requests = []
  let client = system_storage_snapshot(
    Map([(page, { "Members": [] })]),
    requests,
  )
  let missing = parse_resource(system_uri, {
    "Links": { "Storage": { "@odata.id": @json.to_json(page) } },
  })
  let null_link = parse_resource(system_uri, { "Storage": null })
  for system in [missing, null_link] {
    let result = system.system_info().storage(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(
    client.storage(missing) is Missing && client.storage(null_link) is Null,
  )
  assert_true(requests.is_empty())
  let empty = parse_resource(system_uri, {
    "Storage": { "@odata.id": @json.to_json(page) },
  })
  let result = empty.system_info().storage(client)
  assert_true(result.items is Null && result.failures.is_empty())
  assert_eq(requests, [page])
  assert_true(client.storage(empty) is Value([]))
}

///|
async test "system storage requires a collection link on the system and ignores unrelated collections" {
  let page = "/redfish/v1/Storage"
  let link = { "@odata.id": @json.to_json(page) }
  let requests = []
  let client = system_storage_snapshot({}, requests)
  let owner = parse_resource("/redfish/v1/Systems/node", {
    "Storage": [link],
    "SimpleStorage": link,
  })
  try owner.system_info().storage(client) catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a single storage collection link")
  }
  assert_true(requests.is_empty())
}

///|
async test "direct drive inventory requires the subsystem's top-level drive declarations" {
  let requests = []
  let client = system_storage_snapshot({}, requests)
  let shelf = "/redfish/v1/Storage/shelf"
  let disk : Json = { "@odata.id": "/redfish/v1/Chassis/rack/Drives/bay1" }
  let bodies : Array[Json] = [
    {},
    { "Drives": null },
    { "Drives": [] },
    { "Links": { "Drives": [disk] } },
  ]
  for body in bodies {
    let drives = parse_resource(shelf, body).storage().drives(client)
    assert_true(drives.items is Null && drives.failures.is_empty())
  }
  let malformed = parse_resource(shelf, { "Drives": [disk, {}] }).storage()
  try malformed.drives(client) catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a malformed drive declaration to be rejected")
  }
  assert_true(requests.is_empty())
}
