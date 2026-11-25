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
