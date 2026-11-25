///|
async test "storage enclosures and storage hosts are disjoint direct reads" {
  let storage_uri = "/redfish/v1/Systems/node/Storage/array"
  let enclosure = "/redfish/v1/Chassis/storage-enclosures/0"
  let unavailable = "/redfish/v1/Chassis/storage-enclosures/unavailable"
  let spare = "/redfish/v1/Chassis/storage-enclosures/1"
  let host = "/redfish/v1/StorageSystems/catalog/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        storage_uri,
        {
          "Links": {
            "Enclosures": [link(enclosure), link(unavailable), link(spare)],
            "HostingStorageSystems": [link(host)],
            "NVMeoFDiscoverySubsystems": [link("/redfish/v1/Storage/ignored")],
          },
          "Volumes": link(storage_uri + "/Volumes"),
        },
      ),
      (
        enclosure,
        {
          "Id": "0",
          "ChassisType": "StorageEnclosure",
          "Links": { "Drives": [link(enclosure + "/Drives/0")] },
        },
      ),
      (spare, { "Id": "1", "Status": { "Health": "Warning" } }),
      (
        host,
        {
          "Id": "0",
          "Model": "Demo storage host",
          "Status": { "Health": "OK" },
          "Storage": link(host + "/Storage"),
        },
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
  let owner = client.get(storage_uri).storage()
  assert_eq(
    owner.enclosure_uris().value(),
    Some([enclosure, unavailable, spare]),
  )
  assert_eq(owner.hosting_storage_system_uris().value(), Some([host]))
  assert_eq(seen, [storage_uri])
  let enclosures = owner.enclosures(client)
  guard enclosures.items is Value([a, b]) else {
    fail("expected ordered readable storage enclosure summaries")
  }
  assert_eq([a.resource.uri, b.resource.uri], [enclosure, spare])
  assert_eq(a.chassis_type.value(), Some("StorageEnclosure"))
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(enclosures.failures.length(), 1)
  assert_true(enclosures.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(seen, [storage_uri, enclosure, unavailable, spare])
  let systems = owner.hosting_storage_systems(client)
  guard systems.items is Value([s]) else {
    fail("expected the separately declared storage host")
  }
  assert_eq(s.resource.uri, host)
  assert_eq(s.resource.id, a.resource.id)
  assert_eq(s.model.value(), Some("Demo storage host"))
  assert_true(systems.failures.is_empty())
  assert_eq(seen, [storage_uri, enclosure, unavailable, spare, host])
}

///|
async test "absent storage declarations do not derive links from resource paths or discovery" {
  let storage_uri = "/redfish/v1/Systems/node/Storage/array"
  let item = parse_resource(storage_uri, {
    "Enclosures": [{ "@odata.id": "/redfish/v1/Chassis/rack" }],
    "Links": {
      "HostingStorageSystems": null,
      "NVMeoFDiscoverySubsystems": [
        { "@odata.id": "/redfish/v1/Storage/ignored" },
      ],
    },
  }).storage()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(item.enclosure_uris() is Missing)
  assert_true(item.hosting_storage_system_uris() is Null)
  assert_true(item.enclosures(client).items is Null)
  assert_true(item.hosting_storage_systems(client).items is Null)
  assert_eq(seen, [])
}
