///|
async test "system chassis links match one chassis inventory without rereading shared or missing chassis" {
  let systems = "/redfish/v1/Systems"
  let chassis = "/redfish/v1/Chassis"
  let node = systems + "/node"
  let peer = systems + "/peer"
  let rack = chassis + "/rack"
  let bay = chassis + "/bay"
  let shared = chassis + "/shared"
  let missing = chassis + "/unavailable"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        DefaultServiceRoot,
        { "Systems": link(systems), "Chassis": link(chassis) },
      ),
      (systems, { "Members": [link(node), link(peer)] }),
      (
        node,
        { "Links": { "Chassis": [link(rack), link(shared), link(missing)] } },
      ),
      (peer, { "Links": { "Chassis": [link(bay), link(shared)] } }),
      (
        chassis,
        { "Members": [link(bay), link(shared), link(missing), link(rack)] },
      ),
      (rack, { "Id": "rack" }),
      (bay, { "Id": "bay" }),
      (shared, { "Id": "shared" }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let root = client.service_root()
  let hosts = client.list_systems(root)
  let inventory = client.list_chassis(root)
  guard hosts.items is Value([first, second]) else {
    fail("expected two systems")
  }
  guard inventory.items is Value(available) else {
    fail("expected readable chassis")
  }
  assert_eq(available.map(c => c.resource.uri), [bay, shared, rack])
  assert_eq(first.chassis_links().value(), Some([rack, shared, missing]))
  assert_eq(second.chassis_links().value(), Some([bay, shared]))
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [
    DefaultServiceRoot,
    systems,
    node,
    peer,
    chassis,
    bay,
    shared,
    missing,
    rack,
  ])
}

///|
test "unreported physical chassis associations preserve missing null and empty declarations" {
  let uri = "/redfish/v1/Systems/node"
  let unreported : Array[Json] = [
    {},
    { "Links": {} },
    { "Chassis": [{ "@odata.id": "/redfish/v1/Chassis/rack" }] },
  ]
  for json in unreported {
    assert_true(
      parse_resource(uri, json).system_info().chassis_links() is Missing,
    )
  }
  let nulls : Array[Json] = [
    { "Links": null },
    { "Links": { "Chassis": null } },
  ]
  for json in nulls {
    assert_true(parse_resource(uri, json).system_info().chassis_links() is Null)
  }
  assert_true(
    parse_resource(uri, { "Links": { "Chassis": [] } })
    .system_info()
    .chassis_links()
    is Value([]),
  )
}
