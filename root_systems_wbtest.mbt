///|
async test "advertised system discovery retains service order across pages and attributes a missing system" {
  let client = Client::from_inventory({
    "/redfish/v1/": { "Systems": { "@odata.id": "/redfish/v1/Systems" } },
    "/redfish/v1/Systems": {
      "Members": [
        { "@odata.id": "/redfish/v1/Systems/B" },
        { "@odata.id": "/redfish/v1/Systems/unavailable" },
      ],
      "Members@odata.nextLink": "/redfish/v1/Systems?$skip=2",
    },
    "/redfish/v1/Systems?$skip=2": {
      "Members": [{ "@odata.id": "/redfish/v1/Systems/A" }],
    },
    "/redfish/v1/Systems/B": { "Id": "B", "Model": "First node" },
    "/redfish/v1/Systems/A": { "Id": "A", "Model": "Last node" },
  })
  let root = client.service_root()
  let result = client.list_systems(root)
  guard result.items is Value([first, last]) else {
    fail("expected two systems")
  }
  assert_eq(first.resource.id, Some("B"))
  assert_eq(first.model.value(), Some("First node"))
  assert_eq(last.resource.id, Some("A"))
  assert_eq(last.model.value(), Some("Last node"))
  assert_eq(result.failures.length(), 1)
  assert_true(
    result.failures.get("/redfish/v1/Systems/unavailable")
    is Some(HttpStatus(404)),
  )
  try client.systems() catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("strict discovery should stop at the unavailable system")
  }
  let limited = { ..client, max_pages: 1, }
  let partial = limited.list_systems(root)
  guard partial.items is Value([only]) else {
    fail("expected one system from the first page")
  }
  assert_eq(only.resource.id, Some("B"))
  assert_true(partial.failures.get("/redfish/v1/Systems") is Some(PageLimit))
}

///|
async test "root system discovery uses only the advertised collection" {
  let client = Client::from_inventory({
    "/redfish/v1/Systems": {
      "Members": [{ "@odata.id": "/redfish/v1/Systems/A" }],
    },
    "/redfish/v1/Systems/A": { "Id": "A" },
    "/redfish/v1/Systems/empty": { "Members": [] },
  })
  let roots : Array[Json] = [
    {},
    { "Systems": null },
    { "Systems": { "@odata.id": "/redfish/v1/Systems/empty" } },
  ]
  for body in roots {
    let result = client.list_systems(parse_resource(DefaultServiceRoot, body))
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
}
