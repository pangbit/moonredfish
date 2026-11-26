///|
async test "a volume reads only its outgoing pool allocation and retains partial results" {
  let owner = "/redfish/v1/Storage/array/Volumes/V"
  let catalog = "/redfish/v1/Storage/array/Allocations/V"
  let provider = "/redfish/v1/Storage/array/Pools/provider"
  let first = "/redfish/v1/Storage/array/Pools/B"
  let missing = "/redfish/v1/Storage/array/Pools/unavailable"
  let last = "/redfish/v1/Storage/array/Pools/A"
  let next = catalog + "?page=2"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "AllocatedPools": {
            "@odata.id": Json::string(catalog),
            "href": Json::string(provider),
          },
          "Links": { "ProvidingStoragePool": link(provider) },
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (first, { "Id": "B", "AllocatedPools": link(first + "/Children") }),
      (last, { "Id": "A", "Status": { "Health": "Warning" } }),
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
  let volume = client.get(owner).volume()
  assert_eq(volume.providing_storage_pool_uri().value(), Some(provider))
  let result = volume.allocated_pools(client)
  guard result.items is Value([b, a]) else {
    fail("expected two readable pools")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(a.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [owner, catalog, next, first, missing, last])
}

///|
async test "missing allocation links do not fall back to provider or capacity links" {
  let owner = "/redfish/v1/Storage/array/Volumes/V"
  let page = "/redfish/v1/Storage/array/Allocations/empty"
  let requests = []
  let client = drive_volume_fixture(
    Map([(page, (200, "{\"Members\":[]}"))]),
    requests,
  )
  let alternatives : Json = {
    "CapacityBytes": 4096,
    "CapacitySources": [
      { "ProvidingPools": { "@odata.id": Json::string(page) } },
    ],
    "Links": { "ProvidingStoragePool": { "@odata.id": Json::string(page) } },
  }
  for
    body in (
      [
        alternatives,
        { "AllocatedPools": null },
        { "AllocatedPools": { "@odata.id": "" } },
      ] : Array[Json]) {
    let result = parse_resource(owner, body).volume().allocated_pools(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(requests.is_empty())
  let result = parse_resource(owner, {
      "AllocatedPools": { "href": Json::string(page) },
    })
    .volume()
    .allocated_pools(client)
  assert_true(result.items is Null && result.failures.is_empty())
  assert_eq(requests, [page])
}
