///|
async test "drive pool membership and pool dedicated spare roles remain distinct" {
  let member_drive = "/redfish/v1/Chassis/rack/Drives/member"
  let pool = "/redfish/v1/StorageServices/local/Pools/0"
  let spare_a = "/redfish/v1/Chassis/rack/Drives/pool-spare-A"
  let absent = "/redfish/v1/Chassis/rack/Drives/unavailable"
  let spare_b = "/redfish/v1/Chassis/rack/Drives/pool-spare-B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archived = Client::from_inventory(
    Map([
      (
        member_drive,
        {
          "Links": {
            "StoragePools": [link(pool)],
            "Volumes": [
              link("/redfish/v1/Systems/node/Storage/array/Volumes/unrequested"),
            ],
          },
        },
      ),
      (
        pool,
        {
          "Id": "0",
          "Status": { "Health": "OK" },
          "Links": {
            "DedicatedSpareDrives": [link(spare_a), link(absent), link(spare_b)],
          },
          "AllocatedVolumes": link(pool + "/Volumes"),
        },
      ),
      (
        spare_a,
        { "Id": "spare-A", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
      ),
      (
        spare_b,
        { "Id": "spare-B", "CapacityBytes": 536870912, "BlockSizeBytes": 512 },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archived,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archived.resource_get)(c, path, headers, budget)
    },
  }
  let disk = client.get(member_drive).drive()
  assert_eq(disk.storage_pool_uris().value(), Some([pool]))
  assert_eq(seen, [member_drive])
  let known = disk.storage_pools(client)
  guard known.items is Value([catalog]) else {
    fail("expected the explicitly declared storage pool")
  }
  assert_eq(catalog.resource.uri, pool)
  assert_eq(catalog.status.value().unwrap().health.value(), Some("OK"))
  assert_eq(
    catalog.dedicated_spare_drive_uris().value(),
    Some([spare_a, absent, spare_b]),
  )
  assert_eq(seen, [member_drive, pool])
  let spares = catalog.dedicated_spare_drives(client)
  guard spares.items is Value([a, b]) else {
    fail("expected only the declared readable pool spares")
  }
  assert_eq([a.resource.uri, b.resource.uri], [spare_a, spare_b])
  assert_eq(a.capacity_bytes.value(), Some(1073741824.0))
  assert_eq(a.block_size_bytes().value(), Some(4096))
  assert_eq(b.block_size_bytes().value(), Some(512))
  assert_true(a.storage_pool_uris() is Missing)
  assert_eq(spares.failures.length(), 1)
  assert_true(spares.failures.get(absent) is Some(HttpStatus(404)))
  assert_eq(seen, [member_drive, pool, spare_a, absent, spare_b])
}

///|
async test "pool and drive absence do not fall back to volume or general membership" {
  let pool_uri = "/redfish/v1/StorageServices/local/Pools/0"
  let member_drive = parse_resource("/redfish/v1/Chassis/rack/Drives/member", {
    "StoragePools": [{ "@odata.id": Json::string(pool_uri) }],
    "Links": { "Volumes": [{ "@odata.id": pool_uri + "/Volumes/0" }] },
  }).drive()
  let pool = parse_resource(pool_uri, {
    "Links": { "DedicatedSpareDrives": null },
    "AllocatedVolumes": { "@odata.id": pool_uri + "/Volumes" },
  }).storage_pool()
  let archived = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archived,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archived.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(member_drive.storage_pool_uris() is Missing)
  assert_true(pool.dedicated_spare_drive_uris() is Null)
  assert_true(member_drive.storage_pools(client).items is Null)
  assert_true(pool.dedicated_spare_drives(client).items is Null)
  assert_eq(seen, [])
}
