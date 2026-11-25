///|
async test "storage service spare sets come only from its own top-level declaration" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let first = service + "/SpareSets/B"
  let missing = service + "/SpareSets/unavailable"
  let second = service + "/SpareSets/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        service,
        {
          "SpareResourceSets": [link(first), link(missing), link(second)],
          "StoragePools": link(service + "/unrequested-pools"),
          "Links": {
            "SpareResourceSets": [link(service + "/SpareSets/ignored")],
          },
        },
      ),
      (
        first,
        {
          "Id": "B",
          "ResourceType": "Drive",
          "OnLine": true,
          "TimeToProvision": "PT00H02M",
          "Links": {
            "ReplacementSpareSets": [link(service + "/Replacement/unrequested")],
          },
        },
      ),
      (second, { "Id": "A", "OnLine": false, "TimeToProvision": null }),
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
  let owner = client.get_storage_service(service)
  assert_eq(
    owner.spare_resource_set_uris().value(),
    Some([first, missing, second]),
  )
  assert_eq(seen, [service])
  let result = owner.spare_resource_sets(client)
  guard result.items is Value([a, b]) else {
    fail("expected two available declared service spare sets")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.online.value(), Some(true))
  assert_eq(a.time_to_provision.value(), Some("PT00H02M"))
  assert_eq(b.online.value(), Some(false))
  assert_true(b.time_to_provision is Null)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [service, first, missing, second])
}

///|
async test "missing service spare sets do not guess and a supplied collection is explicit" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let catalog = service + "/supplied-spare-sets"
  let uri = catalog + "/0"
  let absent = parse_resource(service, {
    "Links": { "SpareResourceSets": [{ "@odata.id": Json::string(uri) }] },
    "StoragePools": { "@odata.id": service + "/unrequested-pools" },
  }).storage_service()
  let unset = parse_resource(service, { "SpareResourceSets": null }).storage_service()
  let archive = Client::from_inventory(
    Map([
      (catalog, { "Members": [{ "@odata.id": Json::string(uri) }] }),
      (uri, { "Id": "0", "ResourceType": "VendorSpare" }),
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
  assert_true(absent.spare_resource_set_uris() is Missing)
  assert_true(unset.spare_resource_set_uris() is Null)
  assert_true(absent.spare_resource_sets(client).items is Null)
  assert_true(unset.spare_resource_sets(client).items is Null)
  assert_eq(seen, [])
  let supplied = client.list_referenced_spare_resource_sets(catalog)
  guard supplied.items is Value([item]) else {
    fail("expected one summary from the supplied collection")
  }
  assert_eq(item.resource.uri, uri)
  assert_eq(item.resource_type.value(), Some("VendorSpare"))
  assert_true(item.online is Missing)
  assert_eq(seen, [catalog, uri])
}
