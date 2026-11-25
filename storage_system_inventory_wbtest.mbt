///|
async test "storage systems use only their catalog, pages and observed roles" {
  let root_uri = "/redfish/v1/"
  let catalog = "/redfish/v1/StorageSystems/catalog"
  let cursor = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let second = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        root_uri,
        {
          "StorageSystems": link(catalog),
          "Systems": link("/redfish/v1/Systems/ignored"),
          "StorageServices": link("/redfish/v1/StorageServices/ignored"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(second)] }),
      (
        first,
        {
          "Id": "B",
          "Model": "Demo storage host",
          "HostingRoles": ["StorageServer", "VendorStorage"],
          "Status": { "Health": "OK" },
          "Storage": link(first + "/child-storage"),
        },
      ),
      (
        second,
        { "Id": "A", "HostingRoles": null, "Status": { "Health": "Warning" } },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let root = client.service_root()
  assert_eq(seen, [root_uri])
  let items = client.list_storage_systems(root)
  guard items.items is Value([a, b]) else {
    fail("expected two observed provisioned storage systems")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.model.value(), Some("Demo storage host"))
  assert_eq(a.hosting_roles().value(), Some(["StorageServer", "VendorStorage"]))
  assert_true(b.hosting_roles() is Null)
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(items.failures.length(), 1)
  assert_true(items.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [root_uri, catalog, cursor, first, missing, second])
}

///|
async test "no storage systems are inferred and absent roles stay unset" {
  let root_uri = "/redfish/v1/"
  let root = parse_resource(root_uri, {
    "Links": {
      "StorageSystems": { "@odata.id": "/redfish/v1/StorageSystems/catalog" },
    },
    "Systems": { "@odata.id": "/redfish/v1/Systems" },
    "StorageServices": { "@odata.id": "/redfish/v1/StorageServices" },
  })
  let unset = parse_resource(root_uri, { "StorageSystems": null })
  let unknown = parse_resource("/redfish/v1/Systems/node", {
    "Links": { "HostingRoles": ["StorageServer"] },
  }).system_info()
  let empty = parse_resource("/redfish/v1/Systems/other", { "HostingRoles": [] }).system_info()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(unknown.hosting_roles() is Missing)
  assert_true(empty.hosting_roles() is Value([]))
  assert_true(client.list_storage_systems(root).items is Null)
  assert_true(client.list_storage_systems(unset).items is Null)
  assert_eq(seen, [])
}
