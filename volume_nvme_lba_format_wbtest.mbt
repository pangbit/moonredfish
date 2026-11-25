///|
async test "a namespace's reported active LBA data and metadata sizes are not format capabilities" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "BlockSizeBytes": 1024,
          "NVMeNamespaceProperties": {
            "FormattedLBASize": "0x03",
            "LBAFormat": { "LBADataSizeBytes": 4096, "LBAMetadataSizeBytes": 0 },
            "LBAFormats": [{ "LBADataSizeBytes": 512, "LBAMetadataSizeBytes": 8 }],
          },
          "Links": { "Controllers": [{ "@odata.id": uri + "/unrequested-controller" }] },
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
  guard volume.nvme_active_lba_format() is Value(format) else {
    fail("expected the reported active LBA format")
  }
  assert_eq(format.data_size_bytes.value(), Some(4096L))
  assert_eq(format.metadata_size_bytes.value(), Some(0L))
  assert_eq(volume.block_size_bytes().value(), Some(1024L))
  assert_eq(seen, [uri])
}

///|
test "a reported empty active format is different from missing and null" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let missing = parse_resource(uri, {
    "NVMeNamespaceProperties": {
      "FormattedLBASize": "0x03",
      "LBAFormats": [{ "LBADataSizeBytes": 512 }],
    },
  }).volume()
  let unset = parse_resource(uri, {
    "NVMeNamespaceProperties": { "LBAFormat": null },
  }).volume()
  let reported = parse_resource(uri, {
    "NVMeNamespaceProperties": { "LBAFormat": { "LBADataSizeBytes": null } },
  }).volume()
  assert_true(missing.nvme_active_lba_format() is Missing)
  assert_true(unset.nvme_active_lba_format() is Null)
  assert_true(parse_resource(uri, {}).volume().nvme_active_lba_format() is Missing)
  guard reported.nvme_active_lba_format() is Value(format) else {
    fail("expected the explicitly supplied format with no size values")
  }
  assert_true(format.data_size_bytes is Null && format.metadata_size_bytes is Missing)
}
