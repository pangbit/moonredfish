///|
async test "a striped volume reports separate block strip and optimum I/O byte sizes" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "RAIDType": "RAID5",
          "BlockSizeBytes": 4096,
          "MaxBlockSizeBytes": 16384,
          "StripSizeBytes": 65536,
          "OptimumIOSizeBytes": 262144,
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
  let volume = client.get(uri).volume()
  assert_eq(volume.block_size_bytes().value(), Some(4096L))
  assert_eq(volume.max_block_size_bytes().value(), Some(16384L))
  assert_eq(volume.strip_size_bytes().value(), Some(65536L))
  assert_eq(volume.optimum_io_size_bytes.value(), Some(262144L))
  assert_eq(seen, [uri])
}

///|
test "neither RAID type nor optimum I/O supplies default geometry" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let mirror = parse_resource(uri, {
    "RAIDType": "RAID1",
    "OptimumIOSizeBytes": 65536,
  }).volume()
  let explicit = parse_resource(uri, {
    "BlockSizeBytes": null,
    "MaxBlockSizeBytes": 0,
    "StripSizeBytes": null,
  }).volume()
  assert_true(mirror.block_size_bytes() is Missing)
  assert_true(mirror.max_block_size_bytes() is Missing)
  assert_true(mirror.strip_size_bytes() is Missing)
  assert_eq(mirror.optimum_io_size_bytes.value(), Some(65536L))
  assert_true(explicit.block_size_bytes() is Null)
  assert_eq(explicit.max_block_size_bytes().value(), Some(0L))
  assert_true(explicit.strip_size_bytes() is Null)
}
