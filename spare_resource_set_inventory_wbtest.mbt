///|
async test "pool spare resource sets retain order and independent reported availability durations" {
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let first = "/redfish/v1/StorageServices/site/SpareSets/B"
  let missing = "/redfish/v1/StorageServices/site/SpareSets/unavailable"
  let second = "/redfish/v1/StorageServices/site/SpareSets/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        pool,
        {
          "Links": {
            "SpareResourceSets": [link(first), link(missing), link(second)],
            "DedicatedSpareDrives": [
              link("/redfish/v1/Chassis/rack/Drives/unrequested"),
            ],
          },
        },
      ),
      (
        first,
        {
          "Id": "B",
          "OnLine": false,
          "ResourceType": "Drive",
          "TimeToProvision": "PT0S",
          "TimeToReplenish": "PT2H",
          "OnHandLocation": { "Info": "Fixture-only storage detail" },
          "Links": {
            "OnHandSpares": [
              link("/redfish/v1/Chassis/rack/Drives/not-requested"),
            ],
            "ReplacementSpareSets": [
              link("/redfish/v1/StorageServices/site/SpareSets/ignored"),
            ],
          },
        },
      ),
      (
        second,
        {
          "Id": "A",
          "OnLine": null,
          "ResourceType": "VendorSpare",
          "TimeToProvision": null,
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
  let owner = client.get(pool).storage_pool()
  assert_eq(
    owner.spare_resource_set_uris().value(),
    Some([first, missing, second]),
  )
  assert_eq(seen, [pool])
  let result = owner.spare_resource_sets(client)
  guard result.items is Value([a, b]) else {
    fail("expected two explicitly declared readable spare sets")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.online.value(), Some(false))
  assert_eq(a.resource_type.value(), Some("Drive"))
  assert_eq(a.time_to_provision.value(), Some("PT0S"))
  assert_eq(a.time_to_replenish.value(), Some("PT2H"))
  assert_eq(b.resource_type.value(), Some("VendorSpare"))
  assert_true(b.online is Null)
  assert_true(b.time_to_provision is Null)
  assert_true(b.time_to_replenish is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [pool, first, missing, second])
  assert_eq(client.get_spare_resource_set(second).resource.uri, second)
  assert_eq(seen, [pool, first, missing, second, second])
}

///|
async test "missing pool spare sets do not fall back to dedicated spares" {
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let absent = parse_resource(pool, {
    "SpareResourceSets": [{ "@odata.id": pool + "/SpareSets/0" }],
    "Links": {
      "DedicatedSpareDrives": [
        { "@odata.id": "/redfish/v1/Chassis/rack/Drives/not-requested" },
      ],
    },
  }).storage_pool()
  let unset = parse_resource(pool, { "Links": { "SpareResourceSets": null } }).storage_pool()
  let row = parse_resource(pool + "/SpareSets/0", {}).spare_resource_set()
  assert_true(absent.spare_resource_set_uris() is Missing)
  assert_true(unset.spare_resource_set_uris() is Null)
  assert_true(absent.spare_resource_sets(client).items is Null)
  assert_true(unset.spare_resource_sets(client).items is Null)
  assert_true(row.online is Missing)
  assert_true(row.resource_type is Missing)
  assert_eq(seen, [])
}
