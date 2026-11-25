///|
async test "storage-service drives and volumes remain separate from each other and system storage" {
  let owner = "/redfish/v1/StorageServices/catalog/B"
  let drives = owner + "/Media"
  let volumes = owner + "/Exports"
  let next = drives + "?$skiptoken=second"
  let first = drives + "/disk0"
  let missing = drives + "/unavailable"
  let last = drives + "/disk1"
  let volume_uri = volumes + "/disk0"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Drives": link(drives),
          "Volumes": link(volumes),
          "StoragePools": link(owner + "/Pools"),
          "StorageSubsystems": [link("/redfish/v1/Systems/demo/Storage/1")],
        },
      ),
      (
        drives,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "disk0",
          "CapacityBytes": 1073741824,
          "BlockSizeBytes": 4096,
          "Model": "Demo SSD",
          "MediaType": "SSD",
          "Protocol": "NVMe",
          "Metrics": link(first + "/Telemetry"),
        },
      ),
      (last, { "Id": "disk1", "CapacityBytes": null }),
      (volumes, { "Members": [link(volume_uri)] }),
      (
        volume_uri,
        {
          "Id": "disk0",
          "CapacityBytes": 536870912,
          "RAIDType": "RAID1",
          "VolumeType": "Mirrored",
          "Links": { "Drives": [link(first)] },
          "Actions": {
            "#Volume.Initialize": {
              "target": "/redfish/v1/StorageServices/Actions/ignored",
            },
          },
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
  let storage = client.get_storage_service(owner)
  assert_eq(reads, [owner])
  let inventory = storage.drives(client)
  guard inventory.items is Value([a, b]) else {
    fail("expected readable service-scoped media in advertised page order")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.capacity_bytes.value(), Some(1073741824.0))
  assert_eq(a.block_size_bytes().value(), Some(4096L))
  assert_eq(a.model.value(), Some("Demo SSD"))
  assert_eq(a.media_type.value(), Some("SSD"))
  assert_eq(a.protocol.value(), Some("NVMe"))
  assert_true(b.capacity_bytes is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, drives, next, first, missing, last])
  guard storage.volumes(client).items is Value([volume]) else {
    fail("expected independently advertised logical volume")
  }
  assert_eq(volume.resource.uri, volume_uri)
  assert_eq(volume.resource.id, a.resource.id)
  assert_eq(volume.capacity_bytes.value(), Some(536870912.0))
  assert_eq(volume.raid_type.value(), Some("RAID1"))
  assert_eq(volume.volume_type.value(), Some("Mirrored"))
  assert_eq(reads, [
    owner, drives, next, first, missing, last, volumes, volume_uri,
  ])
}

///|
async test "unadvertised service media or volumes do not use system storage" {
  let owner = "/redfish/v1/StorageServices/catalog/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let storage = parse_resource(owner, {
    "Drives": null,
    "StorageSubsystems": [{ "@odata.id": "/redfish/v1/Systems/demo/Storage/1" }],
  }).storage_service()
  let drives = storage.drives(client)
  let volumes = storage.volumes(client)
  assert_true(drives.items is Null && drives.failures.is_empty())
  assert_true(volumes.items is Null && volumes.failures.is_empty())
  assert_eq(reads, [])
}
