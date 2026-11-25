///|
async test "a volume reads only the providing pool it explicitly links" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let provider = "/redfish/v1/StorageServices/site/Placement/other/Pool/B"
  let wire = @json.parse(
    (
      #|{"Capacity":{"Data":{"AllocatedBytes":9007199254740993}},
      #|"AllocatedVolumes":{"@odata.id":"/redfish/v1/unrequested-allocation"}}
    ),
    preserve_number_repr=true,
  )
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Links": { "ProvidingStoragePool": { "@odata.id": Json::string(provider) } },
          "CapacitySources": [{ "ProvidingPools": { "@odata.id": "/redfish/v1/unrequested-providers" } }],
        },
      ),
      (provider, wire),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  assert_eq(volume.providing_storage_pool_uri().value(), Some(provider))
  assert_eq(seen, [uri])
  guard volume.providing_storage_pool(client) is Value(pool) &&
    pool.capacity is Value(capacity) &&
    capacity.data is Value(data) else {
    fail("expected one declared pool and its existing capacity summary")
  }
  assert_eq(pool.resource.uri, provider)
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(seen, [uri, provider])
}

///|
async test "a volume never substitutes an inferred pool and keeps the selected pool's 404" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let unavailable = "/redfish/v1/StorageServices/site/Placement/other/Pool/unavailable"
  let legacy = parse_resource(uri, {
    "ProvidingStoragePool": { "@odata.id": "/redfish/v1/unrequested-root-decoy" },
    "CapacitySources": [{ "ProvidingPools": { "@odata.id": "/redfish/v1/unrequested-providers" } }],
  }).volume()
  let unset = parse_resource(uri, {
    "Links": { "ProvidingStoragePool": null },
  }).volume()
  let missing_target = parse_resource(uri, {
    "Links": { "ProvidingStoragePool": { "@odata.id": Json::string(unavailable) } },
  }).volume()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  assert_true(legacy.providing_storage_pool(client) is Missing)
  assert_true(unset.providing_storage_pool(client) is Null)
  try missing_target.providing_storage_pool(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the providing pool's 404")
  }
  assert_eq(seen, [unavailable])
}
