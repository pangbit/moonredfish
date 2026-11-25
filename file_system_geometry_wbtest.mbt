///|
async test "file-system geometry and naming observations stay independent and local to metadata" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "BlockSizeBytes": 4096,
          "ClusterSizeBytes": 65536,
          "MaxFileNameLengthBytes": 255,
          "CasePreserved": true,
          "CaseSensitive": false,
          "ExportedShares": { "@odata.id": uri + "/unrequested-shares" },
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
  let fs = client.get_file_system(uri)
  assert_eq(fs.block_size_bytes.value(), Some(4096L))
  assert_eq(fs.cluster_size_bytes().value(), Some(65536UL))
  assert_eq(fs.max_file_name_length_bytes().value(), Some(255UL))
  assert_eq(fs.case_preserved().value(), Some(true))
  assert_eq(fs.case_sensitive().value(), Some(false))
  assert_eq(seen, [uri])
}

///|
test "file-system zero null and missing observations never borrow geometry or case behavior" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let missing = parse_resource(uri, {
    "BlockSizeBytes": 4096,
    "CasePreserved": true,
  }).file_system()
  let unset = parse_resource(uri, {
    "ClusterSizeBytes": null,
    "MaxFileNameLengthBytes": 0,
    "CasePreserved": null,
    "CaseSensitive": false,
  }).file_system()
  assert_true(missing.cluster_size_bytes() is Missing)
  assert_true(missing.max_file_name_length_bytes() is Missing)
  assert_true(missing.case_sensitive() is Missing)
  assert_true(unset.cluster_size_bytes() is Null)
  assert_eq(unset.max_file_name_length_bytes().value(), Some(0UL))
  assert_true(unset.case_preserved() is Null)
  assert_eq(unset.case_sensitive().value(), Some(false))
}
