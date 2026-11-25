///|
async test "root storage keeps both pages and a failed member before explicitly reading a declared volume" {
  let root_uri = "/redfish/v1/"
  let catalog = "/redfish/v1/Storage/catalog"
  let cursor = catalog + "?cursor=next"
  let b = catalog + "/B"
  let a = catalog + "/A"
  let bad = catalog + "/unavailable"
  let volumes = b + "/Luns/current"
  let volume = volumes + "/public"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let archive = Client::from_inventory(
    Map([
      (
        root_uri,
        {
          "Storage": link(catalog),
          "StorageServices": link("/redfish/v1/StorageServices/other"),
          "StorageSystems": link("/redfish/v1/StorageSystems/other"),
          "Systems": link("/redfish/v1/Systems/other"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(b), link(bad)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(a)] }),
      (
        b,
        {
          "Id": "B",
          "Status": { "Health": "OK", "HealthRollup": "Warning" },
          "Volumes": link(volumes),
        },
      ),
      (
        a,
        { "Id": "A", "Status": { "Health": "Warning", "HealthRollup": null } },
      ),
      (volumes, { "Members": [link(volume)] }),
      (
        volume,
        { "Id": "public", "RAIDType": "RAID5", "CapacityBytes": 3221225472 },
      ),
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
  let root = client.service_root()
  let configured = {
    ..client,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
  }
  let discovered = configured.list_root_storage(root)
  guard discovered.items is Value([first, second]) &&
    first.status is Value(health) &&
    second.status is Value(next_health) else {
    fail("expected two readable root arrays")
  }
  assert_eq([first.resource.uri, second.resource.uri], [b, a])
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(health.health_rollup.value(), Some("Warning"))
  assert_eq(next_health.health.value(), Some("Warning"))
  assert_true(next_health.health_rollup is Null)
  assert_eq(discovered.failures.length(), 1)
  assert_true(discovered.failures.get(bad) is Some(HttpStatus(404)))
  assert_eq(seen, [root_uri, catalog, cursor, b, bad, a])
  let exported = first.volumes(client)
  guard exported.items is Value([lun]) else {
    fail("expected the selected array's declared logical volume")
  }
  assert_eq(lun.resource.uri, volume)
  assert_eq(lun.raid_type.value(), Some("RAID5"))
  assert_eq(lun.capacity_bytes.value(), Some(3221225472.0))
  assert_true(exported.failures.is_empty())
  assert_true(second.volumes(client).items is Null)
  assert_eq(seen, [root_uri, catalog, cursor, b, bad, a, volumes, volume])
}

///|
async test "omitted or null root Storage never falls back to systems or service catalogs" {
  let root_uri = "/redfish/v1/"
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let bodies : Array[Json] = [
    { "StorageServices": { "@odata.id": "/redfish/v1/StorageServices/other" } },
    {
      "Storage": null,
      "StorageSystems": { "@odata.id": "/redfish/v1/StorageSystems/other" },
    },
  ]
  for body in bodies {
    let result = client.list_root_storage(parse_resource(root_uri, body))
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
  assert_eq(seen.length(), 0)
}
