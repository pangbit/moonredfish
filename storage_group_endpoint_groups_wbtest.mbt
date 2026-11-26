///|
async test "a storage group reads each side's declared endpoint groups in order" {
  let owner = "/redfish/v1/Storage/array/AccessSets/B"
  let base = "/redfish/v1/StorageServices/site/PortSets/"
  let link = fn(id : String) -> Json {
    { "@odata.id": Json::string(base + id) }
  }
  let group = parse_resource(owner, {
    "ClientEndpointGroups": [link("G5"), link("client-missing"), link("G1")],
    "ServerEndpointGroups": [link("G7"), link("server-missing"), link("G4")],
  }).storage_group()
  let saved = Client::from_inventory(
    Map([
      (base + "G5", { "Id": "G5", "GroupType": "Client" }),
      (base + "G1", { "Id": "G1", "GroupType": "Initiator" }),
      (
        base + "G7",
        {
          "Id": "G7",
          "GroupType": "Target",
          "Links": {
            "Endpoints": [{ "@odata.id": "/redfish/v1/Fabrics/f/Endpoints/E7" }],
          },
        },
      ),
      (base + "G4", { "Id": "G4" }),
    ]),
  )
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (saved.resource_get)(c, uri, headers, budget)
    },
  }
  let clients = group.client_endpoint_groups(client)
  guard clients.items is Value([a, b]) else {
    fail("expected two client groups")
  }
  assert_eq([a.resource.uri, b.resource.uri], [base + "G5", base + "G1"])
  assert_true(
    a.group_type is Value("Client") && b.group_type is Value("Initiator"),
  )
  assert_eq(clients.failures.length(), 1)
  assert_true(
    clients.failures.get(base + "client-missing") is Some(HttpStatus(404)),
  )
  assert_eq(reads, [base + "G5", base + "client-missing", base + "G1"])
  reads.clear()
  let servers = group.server_endpoint_groups(client)
  guard servers.items is Value([a, b]) else {
    fail("expected two server groups")
  }
  assert_eq([a.resource.uri, b.resource.uri], [base + "G7", base + "G4"])
  assert_true(a.group_type is Value("Target") && b.group_type is Missing)
  assert_eq(servers.failures.length(), 1)
  assert_true(
    servers.failures.get(base + "server-missing") is Some(HttpStatus(404)),
  )
  assert_eq(reads, [base + "G7", base + "server-missing", base + "G4"])
}

///|
async test "unreported and empty endpoint group lists issue no reads" {
  let owner = "/redfish/v1/Storage/array/AccessSets/A"
  let refs : Json = [
    { "@odata.id": "/redfish/v1/StorageServices/site/PortSets/G1" },
  ]
  let nested : Json = {
    "Links": { "ClientEndpointGroups": refs, "ServerEndpointGroups": refs },
  }
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  for
    body in [
      nested,
      { "ClientEndpointGroups": null, "ServerEndpointGroups": [] },
      { "ClientEndpointGroups": [], "ServerEndpointGroups": null },
    ] {
    let group = parse_resource(owner, body).storage_group()
    let clients = group.client_endpoint_groups(client)
    let servers = group.server_endpoint_groups(client)
    assert_true(clients.items is Null && clients.failures.is_empty())
    assert_true(servers.items is Null && servers.failures.is_empty())
  }
  assert_true(reads.is_empty())
}
