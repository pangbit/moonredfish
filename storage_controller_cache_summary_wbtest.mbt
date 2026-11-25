///|
async test "storage controller cache persistent size and health are independent observations" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Status": { "Health": "OK" },
          "CacheSummary": {
            "TotalCacheSizeMiB": 2048,
            "PersistentCacheSizeMiB": 0,
            "Status": { "Health": "Warning", "HealthRollup": null },
          },
          "Links": { "Drives": [{ "@odata.id": uri + "/unrequested-drive" }] },
        },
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
  let device = client.get(uri).storage_controller()
  guard device.cache_summary() is Value(cache) &&
    device.status is Value(controller_status) &&
    cache.status is Value(cache_status) else {
    fail("expected separate cache and controller status")
  }
  assert_eq(cache.total_size_mib.value(), Some(2048UL))
  assert_eq(cache.persistent_size_mib.value(), Some(0UL))
  assert_eq(controller_status.health.value(), Some("OK"))
  assert_eq(cache_status.health.value(), Some("Warning"))
  assert_true(cache_status.health_rollup is Null)
  assert_eq(seen, [uri])
}

///|
test "an absent or null controller cache does not acquire sizes or a health fallback" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let missing = parse_resource(uri, {
    "TotalCacheSizeMiB": 2048,
    "Status": { "Health": "OK" },
  }).storage_controller()
  let unset = parse_resource(uri, { "CacheSummary": null }).storage_controller()
  let passed = parse_resource(uri, {
    "CacheSummary": { "TotalCacheSizeMiB": null, "Status": null },
  }).storage_controller()
  assert_true(missing.cache_summary() is Missing)
  assert_true(unset.cache_summary() is Null)
  guard passed.cache_summary() is Value(cache) else {
    fail("expected an explicitly supplied cache object")
  }
  assert_true(cache.total_size_mib is Null && cache.persistent_size_mib is Missing && cache.status is Null)
}
