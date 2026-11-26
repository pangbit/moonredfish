///|
async test "cache data members and their declared sources are separate one-hop reads" {
  let base = "/redfish/v1/Storage/array/Volumes/"
  let owner = base + "4"
  let b = base + "9"
  let a = base + "2"
  let missing = base + "unavailable"
  let retired = base + "retired"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Id": "4",
          "Links": { "CacheDataVolumes": [link(b), link(missing), link(a)] },
        },
      ),
      (b, { "Id": "9", "Links": { "CacheVolumeSource": link(owner) } }),
      (a, { "Id": "2", "Links": { "CacheVolumeSource": link(retired) } }),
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
  assert_eq(volume.cache_data_volume_uris().value(), Some([b, missing, a]))
  assert_eq(seen, [owner])
  let members = volume.cache_data_volumes(client)
  guard members.items is Value([first, last]) else {
    fail("expected two readable data volumes")
  }
  assert_eq([first.resource.id, last.resource.id], [Some("9"), Some("2")])
  assert_eq(members.failures.length(), 1)
  assert_true(members.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [owner, b, missing, a])
  assert_eq(first.cache_volume_source_uri().value(), Some(owner))
  guard first.cache_volume_source(client) is Value(source) else {
    fail("expected declared source volume")
  }
  assert_eq(source.resource.id, Some("4"))
  try last.cache_volume_source(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected a 404 at the advertised source")
  }
  assert_eq(seen, [owner, b, missing, a, owner, retired])
}

///|
async test "absent, null and empty cache declarations remain visible without a GET" {
  let uri = "/redfish/v1/Storage/array/Volumes/X"
  let other : Json = { "@odata.id": "/redfish/v1/Storage/array/Volumes/Y" }
  let missing = parse_resource(uri, {
    "CacheDataVolumes": [other],
    "CacheVolumeSource": other,
  }).volume()
  let unset = parse_resource(uri, {
    "Links": { "CacheDataVolumes": null, "CacheVolumeSource": null },
  }).volume()
  let empty = parse_resource(uri, {
    "Links": {
      "CacheDataVolumes": [],
      "CacheVolumeSource": { "@odata.id": "" },
    },
  }).volume()
  assert_true(
    missing.cache_data_volume_uris() is Missing &&
    missing.cache_volume_source_uri() is Missing,
  )
  assert_true(
    unset.cache_data_volume_uris() is Null &&
    unset.cache_volume_source_uri() is Null,
  )
  assert_true(
    empty.cache_data_volume_uris() is Value([]) &&
    empty.cache_volume_source_uri() is Value(""),
  )
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  assert_true(missing.cache_volume_source(client) is Missing)
  assert_true(unset.cache_volume_source(client) is Null)
  assert_true(empty.cache_volume_source(client) is Null)
  for volume in [missing, unset, empty] {
    let members = volume.cache_data_volumes(client)
    assert_true(members.items is Null && members.failures.is_empty())
  }
  assert_true(reads.is_empty())
}
