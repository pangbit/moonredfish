///|
async test "endpoint group reads declared members in order across a missing record" {
  let base = "/redfish/v1/StorageServices/site"
  let owner = base + "/PortSets/G7"
  let first = base + "/Endpoints/E7"
  let missing = base + "/Endpoints/unavailable"
  let last = base + "/Endpoints/E2"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Links": {
            "Endpoints": [link(first), link(missing), link(last)],
            "Connections": [link(base + "/Connections/C7")],
          },
        },
      ),
      (
        first,
        {
          "Id": "E7",
          "Name": "Fabric port seven",
          "Status": { "State": "Disabled", "Health": "Critical", "HealthRollup": "Critical" },
          "EndpointProtocol": "FC",
          "Links": {
            "MutuallyExclusiveEndpoints": [link(base + "/Endpoints/peer")],
          },
        },
      ),
      (last, { "Id": "E2", "EndpointProtocol": "SAS" }),
    ]),
  )
  let seen = []
  let client = {
    ..saved,
    resource_get: (c, uri, headers, budget) => {
      seen.push(uri)
      (saved.resource_get)(c, uri, headers, budget)
    },
  }
  let group = client.get(owner).endpoint_group()
  assert_eq(group.endpoint_uris().value(), Some([first, missing, last]))
  assert_eq(seen, [owner])
  let members = group.endpoints(client)
  guard members.items is Value([a, b]) else {
    fail("expected two readable members")
  }
  assert_eq([a.uri, b.uri], [first, last])
  assert_eq([a.id, b.id], [Some("E7"), Some("E2")])
  assert_eq(a.name, Some("Fabric port seven"))
  assert_true(a.endpoint_protocol is Value("FC"))
  guard a.status is Value(status) else { fail("expected saved endpoint status") }
  assert_true(status.state is Value("Disabled") && status.health is Value("Critical"))
  assert_true(status.health_rollup is Value("Critical") && b.status is Missing)
  assert_true(b.endpoint_protocol is Value("SAS"))
  assert_eq(members.failures.length(), 1)
  assert_true(members.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [owner, first, missing, last])
}

///|
async test "omitted null and empty endpoint declarations require no reads" {
  let path = "/redfish/v1/StorageServices/site/PortSets/G1"
  let unrelated = { "@odata.id": "/redfish/v1/Fabrics/other/Endpoints/E1" }
  let absent = parse_resource(path, {
    "Endpoints": [unrelated],
    "Links": { "Connections": [unrelated] },
  }).endpoint_group()
  let unset = parse_resource(path, { "Links": { "Endpoints": null } }).endpoint_group()
  let empty = parse_resource(path, { "Links": { "Endpoints": [] } }).endpoint_group()
  assert_true(absent.endpoint_uris() is Missing)
  assert_true(unset.endpoint_uris() is Null)
  assert_true(empty.endpoint_uris() is Value([]))
  let client = Client::from_inventory(Map([]))
  for group in [absent, unset, empty] {
    let members = group.endpoints(client)
    assert_true(members.items is Null && members.failures.is_empty())
  }
  let endpoint = "/redfish/v1/Fabrics/other/Endpoints/E1"
  assert_true(
    parse_resource(endpoint, {}).endpoint().endpoint_protocol is Missing,
  )
  assert_true(
    parse_resource(endpoint, { "EndpointProtocol": null }).endpoint().endpoint_protocol
    is Null,
  )
}
