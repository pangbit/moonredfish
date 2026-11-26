///|
async test "saved volume client endpoints retain order and stop at the endpoint record" {
  let uri = "/redfish/v1/Storage/array/Disks/73"
  let site = "/redfish/v1/StorageServices/site"
  let base = site + "/Endpoints/"
  let first = base + "E9"
  let missing = base + "client-not-captured"
  let last = base + "E3"
  let link = fn(p : String) -> Json { { "@odata.id": Json::string(p) } }
  let saved = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Links": {
            "ClientEndpoints": [link(first), link(missing), link(last)],
          },
          "Connections": [link(site + "/RecordedPaths/C7")],
        },
      ),
      (first, { "Id": "E9", "EndpointProtocol": "SAS" }),
      (
        last,
        {
          "Id": "E3",
          "Name": "Fabric port three",
          "EndpointProtocol": "FC",
          "Links": { "MutuallyExclusiveEndpoints": [link(base + "E2")] },
        },
      ),
    ]),
  )
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (saved.resource_get)(c, path, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  assert_eq(volume.client_endpoint_uris().value(), Some([first, missing, last]))
  assert_eq(reads, [uri])
  let result = volume.client_endpoints(client)
  guard result.items is Value([a, b]) else {
    fail("expected two client endpoints")
  }
  assert_eq([a.uri, b.uri], [first, last])
  assert_eq([a.id, b.id], [Some("E9"), Some("E3")])
  assert_eq(b.name, Some("Fabric port three"))
  assert_true(
    a.endpoint_protocol is Value("SAS") && b.endpoint_protocol is Value("FC"),
  )
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [uri, first, missing, last])
}

///|
async test "undeclared client endpoints do not use a volume's connections or top-level namesake" {
  let uri = "/redfish/v1/Storage/array/Disks/09"
  let absent = parse_resource(uri, {
    "ClientEndpoints": [{ "@odata.id": "/redfish/v1/Endpoints/E7" }],
    "Connections": [{ "@odata.id": "/redfish/v1/Connections/C7" }],
  }).volume()
  let unset = parse_resource(uri, { "Links": { "ClientEndpoints": null } }).volume()
  let empty = parse_resource(uri, { "Links": { "ClientEndpoints": [] } }).volume()
  assert_true(absent.client_endpoint_uris() is Missing)
  assert_true(unset.client_endpoint_uris() is Null)
  assert_true(empty.client_endpoint_uris() is Value([]))
  let client = Client::from_inventory(Map([]))
  for volume in [absent, unset, empty] {
    let result = volume.client_endpoints(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}
