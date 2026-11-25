///|
async test "volume cache policies and state are reported independently without reading journal media" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ReadCachePolicy": "AdaptiveReadAhead",
          "WriteCachePolicy": "ProtectedWriteBack",
          "WriteCacheState": "Degraded",
          "WriteHoleProtectionPolicy": "Journaling",
          "Links": { "JournalingMedia": { "@odata.id": uri + "/unrequested-journal" } },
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
  let volume = client.get(uri).volume()
  assert_eq(volume.read_cache_policy().value(), Some("AdaptiveReadAhead"))
  assert_eq(volume.write_cache_policy().value(), Some("ProtectedWriteBack"))
  assert_eq(volume.write_cache_state().value(), Some("Degraded"))
  assert_eq(volume.write_hole_protection_policy().value(), Some("Journaling"))
  assert_eq(seen, [uri])
}

///|
test "volume cache observations do not infer defaults or discard unfamiliar reported text" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let explicit = parse_resource(uri, {
    "ReadCachePolicy": "",
    "WriteCachePolicy": "VendorPolicy",
    "WriteCacheState": null,
  }).volume()
  let off = parse_resource(uri, { "WriteHoleProtectionPolicy": "Off" }).volume()
  assert_true(off.read_cache_policy() is Missing)
  assert_true(off.write_cache_policy() is Missing)
  assert_true(off.write_cache_state() is Missing)
  assert_eq(off.write_hole_protection_policy().value(), Some("Off"))
  assert_eq(explicit.read_cache_policy().value(), Some(""))
  assert_eq(explicit.write_cache_policy().value(), Some("VendorPolicy"))
  assert_true(explicit.write_cache_state() is Null)
  assert_true(explicit.write_hole_protection_policy() is Missing)
}
