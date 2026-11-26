///|
async test "saved connection inventory reads record pages and preserves group references without resolving them" {
  let owner = "/redfish/v1/StorageServices/site"
  let catalog = owner + "/RecordedPaths"
  let first = catalog + "/C7"
  let missing = catalog + "/unavailable"
  let last = catalog + "/C2"
  let next = catalog + "?page=2"
  let g3 = owner + "/PortSets/G3"
  let g1 = owner + "/PortSets/G1"
  let g7 = owner + "/PortSets/G7"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (owner, { "Connections": link(catalog) }),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "C7",
          "Name": "Ledger path",
          "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Warning" },
          "ConnectionType": "Storage",
          "Links": {
            "InitiatorEndpointGroups": [link(g3), link(g1)],
            "TargetEndpointGroups": [link(g7)],
            "InitiatorEndpoints": [link(owner + "/Endpoints/E3")],
            "TargetEndpoints": [link(owner + "/Endpoints/E7")],
          },
        },
      ),
      (
        last,
        {
          "Id": "C2",
          "Links": {
            "InitiatorEndpointGroups": [],
            "TargetEndpointGroups": null,
          },
        },
      ),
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
  let records = client.get_storage_service(owner).connections(client)
  guard records.items is Value([ledger, archive]) else {
    fail("expected two readable records")
  }
  assert_eq([ledger.uri, archive.uri], [first, last])
  assert_eq([ledger.id, archive.id], [Some("C7"), Some("C2")])
  assert_eq(ledger.name, Some("Ledger path"))
  assert_true(ledger.connection_type is Value("Storage"))
  guard ledger.status is Value(status) else { fail("expected saved connection status") }
  assert_true(status.state is Value("Enabled") && status.health is Value("OK"))
  assert_true(status.health_rollup is Value("Warning") && archive.status is Missing)
  assert_eq(ledger.initiator_endpoint_group_uris.value(), Some([g3, g1]))
  assert_eq(ledger.target_endpoint_group_uris.value(), Some([g7]))
  assert_true(archive.initiator_endpoint_group_uris is Value([]))
  assert_true(archive.target_endpoint_group_uris is Null)
  assert_eq(records.failures.length(), 1)
  assert_true(records.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [owner, catalog, next, first, missing, last])
}

///|
async test "saved records do not infer connections or group lists from endpoint catalogs" {
  let owner = "/redfish/v1/StorageServices/site"
  let service = parse_resource(owner, {
    "EndpointGroups": { "@odata.id": owner + "/PortSets" },
  }).storage_service()
  let client = Client::from_inventory(Map([]))
  let result = service.connections(client)
  assert_true(result.items is Null && result.failures.is_empty())
  let record = parse_resource(owner + "/RecordedPaths/C1", {
    "Links": {
      "InitiatorEndpoints": [{ "@odata.id": owner + "/Endpoints/E1" }],
    },
  }).connection()
  assert_true(record.connection_type is Missing)
  assert_true(record.initiator_endpoint_group_uris is Missing)
  assert_true(record.target_endpoint_group_uris is Missing)
}

///|
test "connection and endpoint retain null status and independently supplied status properties" {
  let base = "/redfish/v1/StorageServices/site"
  let record = base + "/RecordedPaths/C7"
  let port = base + "/Endpoints/E7"
  let unset : Json = { "Status": null }
  assert_true(parse_resource(record, unset).connection().status is Null)
  assert_true(parse_resource(port, unset).endpoint().status is Null)
  let connection = parse_resource(record, {
    "Status": { "Health": null, "State": "VendorState" },
    "Links": { "TargetEndpoints": [{ "@odata.id": Json::string(port) }] },
  }).connection()
  let endpoint = parse_resource(port, {
    "Status": { "HealthRollup": "Warning" },
  }).endpoint()
  guard connection.status is Value(c) && endpoint.status is Value(p) else {
    fail("expected both partial status objects")
  }
  assert_true(
    c.health is Null &&
    c.state is Value("VendorState") &&
    c.health_rollup is Missing,
  )
  assert_true(
    p.health_rollup is Value("Warning") &&
    p.health is Missing &&
    p.state is Missing,
  )
}
