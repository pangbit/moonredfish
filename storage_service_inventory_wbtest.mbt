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
async test "a storage service reads only the resource it declares as its host" {
  let service_uri = "/redfish/v1/StorageServices/site"
  let host_uri = "/redfish/v1/Systems/storage-node-4"
  let missing_uri = "/redfish/v1/Systems/not-captured"
  let saved = Client::from_inventory(
    Map([
      (
        service_uri,
        {
          "Links": { "HostingSystem": { "@odata.id": Json::string(host_uri) } },
        },
      ),
      (
        host_uri,
        {
          "Id": "storage-node-4",
          "Name": "Archive controller",
          "@odata.type": "#ComputerSystem.v1_20_0.ComputerSystem",
          "Storage": { "@odata.id": Json::string(host_uri + "/Storage") },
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
  let service = client.get_storage_service(service_uri)
  assert_eq(service.hosting_system_uri().value(), Some(host_uri))
  assert_eq(reads, [service_uri])
  guard service.hosting_system(client) is Value(host) else {
    fail("expected host resource")
  }
  assert_eq(host.uri, host_uri)
  assert_eq(host.id, Some("storage-node-4"))
  assert_eq(host.name, Some("Archive controller"))
  assert_eq(host.resource_type, Some("#ComputerSystem.v1_20_0.ComputerSystem"))
  assert_eq(reads, [service_uri, host_uri])
  let standby = parse_resource("/redfish/v1/StorageServices/standby", {
    "Links": { "HostingSystem": { "@odata.id": Json::string(missing_uri) } },
  }).storage_service()
  reads.clear()
  try standby.hosting_system(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the declared host's 404")
  }
  assert_eq(reads, [missing_uri])
}

///|
async test "a missing hosting link does not select a system from the service path or other fields" {
  let uri = "/redfish/v1/Systems/nearby/StorageServices/site"
  let nearby : Json = { "@odata.id": "/redfish/v1/Systems/nearby" }
  let absent = parse_resource(uri, {
    "HostingSystem": nearby,
    "Links": { "HostingStorageSystems": [nearby] },
  }).storage_service()
  let unset = parse_resource(uri, { "Links": { "HostingSystem": null } }).storage_service()
  let empty = parse_resource(uri, { "Links": { "HostingSystem": {} } }).storage_service()
  let client = Client::from_inventory(Map([]))
  assert_true(absent.hosting_system_uri() is Missing)
  assert_true(unset.hosting_system_uri() is Null)
  assert_true(empty.hosting_system_uri() is Value(""))
  assert_true(absent.hosting_system(client) is Missing)
  assert_true(unset.hosting_system(client) is Null)
  assert_true(empty.hosting_system(client) is Null)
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

///|
test "saved service counts read four independent root annotations" {
  let wire = @json.parse(
    (
      #|{"LinesOfService":[],"LinesOfService@odata.count":9223372036854775807,
      #| "StorageSubsystems":[{"@odata.id":"/redfish/v1/Storage/A"}],"StorageSubsystems@odata.count":9007199254740993,
      #| "SpareResourceSets":[],"SpareResourceSets@odata.count":7,"Redundancy@odata.count":2}
    ),
    preserve_number_repr=true,
  )
  let service = parse_resource("/redfish/v1/StorageServices/demo", wire).storage_service()
  assert_eq(service.lines_of_service_count().value(), Some(9223372036854775807L))
  assert_eq(service.storage_subsystems_count().value(), Some(9007199254740993L))
  assert_eq(service.spare_resource_sets_count().value(), Some(7L))
  assert_eq(service.redundancy_count().value(), Some(2L))
}

///|
test "service counts preserve absence, null and zero independently of members or health" {
  let counts = fn(record : Json) -> Array[Field[Int64]] raise RedfishError {
    let s = parse_resource("/redfish/v1/StorageServices/demo", record).storage_service()
    [s.lines_of_service_count(), s.storage_subsystems_count(), s.spare_resource_sets_count(), s.redundancy_count()]
  }
  assert_true(counts({
    "LinesOfService": [], "StorageSubsystems": [{ "@odata.id": "/redfish/v1/Storage/A" }],
    "SpareResourceSets": [], "Status": { "Health": "Warning" },
    "Links": {
      "LinesOfService@odata.count": 1, "StorageSubsystems@odata.count": 2,
      "SpareResourceSets@odata.count": 3, "Redundancy@odata.count": 4,
    },
  }) is [Missing, Missing, Missing, Missing])
  assert_true(counts({
    "LinesOfService@odata.count": 0, "StorageSubsystems@odata.count": null,
    "SpareResourceSets@odata.count": null, "Redundancy@odata.count": 0,
  }) is [Value(0L), Null, Null, Value(0L)])
  assert_true(counts({
    "LinesOfService@odata.count": null, "StorageSubsystems@odata.count": 0,
    "SpareResourceSets@odata.count": 0, "Redundancy@odata.count": null,
  }) is [Null, Value(0L), Value(0L), Null])
}

///|
test "saved storage service reads only its own identifier and ordered collection URIs" {
  let path = "/redfish/v1/StorageServices/demo"
  let b = path + "/LinesOfService/B"
  let a = path + "/LinesOfService/A"
  let service = parse_resource(path, {
    "Id": "demo",
    "Identifier": { "DurableName": "0007-Ab", "DurableNameFormat": "FutureFormat" },
    "LinesOfService": [
      { "@odata.id": Json::string(b) },
      { "@odata.id": Json::string(a) },
      { "@odata.id": Json::string(b) },
    ],
    "LinesOfService@odata.count": 11,
  }).storage_service()
  guard service.identifier() is Value(id) else { fail("expected a service identifier") }
  assert_true(id.durable_name is Value("0007-Ab") && id.durable_name_format is Value("FutureFormat"))
  assert_eq(service.line_of_service_collection_uris().value(), Some([b, a, b]))
  assert_eq(service.lines_of_service_count().value(), Some(11L))
}

///|
test "absent service identity and links stay separate from an empty object or list" {
  let path = "/redfish/v1/StorageServices/demo"
  let absent = parse_resource(path, {
    "Id": "demo", "Identifiers": [{ "DurableName": "different" }],
    "LinesOfService@odata.count": 5,
    "Links": { "LinesOfService": [{ "@odata.id": "/redfish/v1/StorageServices/other" }] },
  }).storage_service()
  assert_true(absent.identifier() is Missing && absent.line_of_service_collection_uris() is Missing)
  let unset = parse_resource(path, { "Identifier": null, "LinesOfService": null }).storage_service()
  assert_true(unset.identifier() is Null && unset.line_of_service_collection_uris() is Null)
  let empty = parse_resource(path, { "Identifier": {}, "LinesOfService": [] }).storage_service()
  assert_true(empty.line_of_service_collection_uris() is Value([]))
  guard empty.identifier() is Value(id) else { fail("expected an empty service identifier") }
  assert_true(id.durable_name is Missing && id.durable_name_format is Missing)
  let partial = parse_resource(path, {
    "Identifier": { "DurableName": "", "DurableNameFormat": null },
  }).storage_service()
  guard partial.identifier() is Value(id) else { fail("expected the saved identifier fields") }
  assert_true(id.durable_name is Value("") && id.durable_name_format is Null)
}
