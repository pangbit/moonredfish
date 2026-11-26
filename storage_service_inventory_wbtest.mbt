///|
async test "Swordfish storage services remain separate from root or system storage inventory" {
  let root = "/redfish/v1/"
  let catalog = root + "StorageServices/catalog"
  let next = catalog + "?$skiptoken=second"
  let first = catalog + "/B"
  let unavailable = catalog + "/unavailable"
  let last = catalog + "/A"
  let drive_uri = first + "/Media"
  let pool_uri = first + "/Pools"
  let volume_uri = first + "/Exports"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        root,
        {
          "StorageServices": link(catalog),
          "Storage": link(root + "Storage"),
          "Systems": link(root + "Systems"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "Status": { "Health": "OK", "HealthRollup": "Warning" },
          "Drives": link(drive_uri),
          "StoragePools": link(pool_uri),
          "Volumes": link(volume_uri),
          "Endpoints": link(first + "/Endpoints"),
          "DefaultClassOfService": link(first + "/Policy"),
          "Metrics": link(first + "/Metrics"),
        },
      ),
      (
        last,
        {
          "Id": "A",
          "StoragePools": null,
          "Status": { "Health": "VendorHealth" },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let inventory = client.list_storage_services(client.service_root())
  guard inventory.items is Value([b, a]) &&
    b.status is Value(health) &&
    a.status is Value(vendor) else {
    fail("expected both readable storage service summaries")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(
    [b.drives_uri.value(), b.storage_pools_uri.value(), b.volumes_uri.value()],
    [Some(drive_uri), Some(pool_uri), Some(volume_uri)],
  )
  assert_eq([health.health.value(), health.health_rollup.value()], [
    Some("OK"),
    Some("Warning"),
  ])
  assert_eq(vendor.health.value(), Some("VendorHealth"))
  assert_true(
    a.storage_pools_uri is Null &&
    a.drives_uri is Missing &&
    a.volumes_uri is Missing,
  )
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [root, catalog, next, first, unavailable, last])
  assert_eq(client.get_storage_service(last).resource.uri, last)
}

///|
async test "missing or null StorageServices do not substitute another storage collection" {
  let root = "/redfish/v1/"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(root, {
    "Storage": { "@odata.id": "/redfish/v1/Storage" },
  })
  let explicit_null = parse_resource(root, { "StorageServices": null })
  for item in [absent, explicit_null] {
    let inventory = client.list_storage_services(item)
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
async test "storage service catalogs stay separate across pages and member failures" {
  let owner = "/redfish/v1/StorageServices/site"
  let managed = owner + "/ManagedPorts"
  let checkpoints = owner + "/Checkpoints"
  let ports = owner + "/PortSets"
  let sets = "/redfish/v1/Storage/array/AccessSets"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let service = parse_resource(owner, {
    "ConsistencyGroups": link(checkpoints),
    "EndpointGroups": link(ports),
    "Endpoints": link(managed),
    "StorageGroups": link(sets),
    "Connections": link(owner + "/Connections"),
  }).storage_service()
  let rows : Map[String, Json] = Map([])
  for catalog in [checkpoints, sets, ports, managed] {
    rows[catalog] = {
      "Members": [link(catalog + "/B"), link(catalog + "/unavailable")],
      "Members@odata.nextLink": Json::string(catalog + "?next=2"),
    }
    rows[catalog + "?next=2"] = { "Members": [link(catalog + "/A")] }
    rows[catalog + "/A"] = { "Id": "A" }
  }
  rows[checkpoints + "/B"] = {
    "Id": "B",
    "ConsistencyType": "ApplicationConsistent",
    "Volumes": [link(owner + "/Volumes/73")],
  }
  rows[ports + "/B"] = {
    "Id": "B",
    "GroupType": "Target",
    "Links": {
      "Endpoints": [link(owner + "/Endpoints/E7")],
      "Connections": [link(owner + "/Connections/C7")],
    },
  }
  rows[ports + "/A"] = { "Id": "A", "GroupType": "Initiator" }
  rows[managed + "/B"] = { "Id": "E9", "EndpointProtocol": "SAS" }
  rows[managed + "/A"] = {
    "Id": "E7",
    "EndpointProtocol": "FC",
    "Links": { "MutuallyExclusiveEndpoints": [link(owner + "/Endpoints/peer")] },
  }
  rows[sets + "/B"] = {
    "Id": "B",
    "MappedVolumes": [
      { "LogicalUnitNumber": "0007", "Volume": link(owner + "/Volumes/41") },
    ],
  }
  let saved = Client::from_inventory(rows)
  let reads = []
  let client = {
    ..saved,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (saved.resource_get)(c, uri, headers, budget)
    },
  }
  let expected = fn(catalog : String) {
    [
      catalog,
      catalog + "?next=2",
      catalog + "/B",
      catalog + "/unavailable",
      catalog + "/A",
    ]
  }
  let consistent = service.consistency_groups(client)
  guard consistent.items is Value([b, a]) else {
    fail("expected both consistency groups")
  }
  assert_eq([b.resource.uri, a.resource.uri], [
    checkpoints + "/B",
    checkpoints + "/A",
  ])
  assert_true(b.consistency_type is Value("ApplicationConsistent"))
  assert_eq(consistent.failures.length(), 1)
  assert_true(
    consistent.failures.get(checkpoints + "/unavailable")
    is Some(HttpStatus(404)),
  )
  assert_eq(reads, expected(checkpoints))
  reads.clear()
  let storage = service.storage_groups(client)
  guard storage.items is Value([b, a]) else {
    fail("expected both storage groups")
  }
  assert_eq([b.resource.uri, a.resource.uri], [sets + "/B", sets + "/A"])
  guard b.mapped_volumes is Value([Value(mapping)]) else {
    fail("expected one inline mapping")
  }
  assert_true(mapping.logical_unit_number is Value("0007"))
  assert_eq(storage.failures.length(), 1)
  assert_true(
    storage.failures.get(sets + "/unavailable") is Some(HttpStatus(404)),
  )
  assert_eq(reads, expected(sets))
  reads.clear()
  let endpoints = service.endpoint_groups(client)
  guard endpoints.items is Value([b, a]) else {
    fail("expected both endpoint groups")
  }
  assert_eq([b.resource.uri, a.resource.uri], [ports + "/B", ports + "/A"])
  assert_eq([b.group_type.value(), a.group_type.value()], [
    Some("Target"),
    Some("Initiator"),
  ])
  assert_eq(endpoints.failures.length(), 1)
  assert_true(
    endpoints.failures.get(ports + "/unavailable") is Some(HttpStatus(404)),
  )
  assert_eq(reads, expected(ports))
  reads.clear()
  let managed_endpoints = service.endpoints(client)
  guard managed_endpoints.items is Value([first, last]) else {
    fail("expected both readable service endpoints")
  }
  assert_eq([first.uri, last.uri], [managed + "/B", managed + "/A"])
  assert_eq([first.id, last.id], [Some("E9"), Some("E7")])
  assert_true(first.endpoint_protocol is Value("SAS"))
  assert_true(last.endpoint_protocol is Value("FC"))
  assert_eq(managed_endpoints.failures.length(), 1)
  assert_true(
    managed_endpoints.failures.get(managed + "/unavailable")
    is Some(HttpStatus(404)),
  )
  assert_eq(reads, expected(managed))
}

///|
async test "absent service group catalogs do not fall back to other collections" {
  let owner = "/redfish/v1/StorageServices/site"
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  let alternatives : Json = {
    "ClientEndpointGroups": { "@odata.id": owner + "/Clients" },
    "ServerEndpointGroups": { "@odata.id": owner + "/Servers" },
    "Endpoints": { "@odata.id": owner + "/Endpoints" },
    "Connections": { "@odata.id": owner + "/Connections" },
  }
  for
    body in [
      alternatives,
      { "StorageGroups": null, "ConsistencyGroups": {}, "EndpointGroups": null },
      { "StorageGroups": {}, "ConsistencyGroups": null, "EndpointGroups": {} },
    ] {
    let service = parse_resource(owner, body).storage_service()
    let consistency = service.consistency_groups(client)
    let storage = service.storage_groups(client)
    let endpoints = service.endpoint_groups(client)
    assert_true(endpoints.items is Null && endpoints.failures.is_empty())
    assert_true(consistency.items is Null && consistency.failures.is_empty())
    assert_true(storage.items is Null && storage.failures.is_empty())
  }
  assert_true(reads.is_empty())
}

///|
async test "undeclared service endpoints do not expand group or nested links" {
  let owner = "/redfish/v1/StorageServices/site"
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  let elsewhere : Json = {
    "EndpointGroups": { "@odata.id": owner + "/PortSets" },
    "Links": { "Endpoints": [{ "@odata.id": owner + "/Endpoints/E2" }] },
  }
  for body in [elsewhere, { "Endpoints": null }, { "Endpoints": {} }] {
    let result = parse_resource(owner, body).storage_service().endpoints(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "endpoint groups retain reported role text and distinguish missing and null" {
  let path = "/redfish/v1/StorageServices/site/PortSets/G7"
  let absent = parse_resource(path, { "Name": "Target" }).endpoint_group()
  let unset = parse_resource(path, { "GroupType": null }).endpoint_group()
  assert_true(absent.group_type is Missing)
  assert_true(unset.group_type is Null)
  for role in ["Server", "Client"] {
    let group = parse_resource(path, { "GroupType": Json::string(role) }).endpoint_group()
    assert_eq(group.group_type.value(), Some(role))
  }
}

///|
test "storage service metadata does not invent malformed collection links" {
  let path = "/redfish/v1/StorageServices/catalog/B"
  try
    parse_resource(path, {
      "StoragePools": ["/redfish/v1/StorageServices/catalog/B/Pools"],
    }).storage_service()
  catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a collection link object")
  }
}
