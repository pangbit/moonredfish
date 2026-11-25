///|
async test "NVMe format count and options stay separate from the active format" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "NVMeNamespaceProperties": {
            "FormattedLBASize": "0x0003",
            "NumberLBAFormats": 6,
            "LBAFormatsSupported": ["LBAFormat3", null, "", "LBAFormat0"],
            "LBAFormat": { "LBADataSizeBytes": 4096, "LBAMetadataSizeBytes": 0 },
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
  guard volume.nvme_lba_format_report() is Value(info) &&
    volume.nvme_active_lba_format() is Value(active) else {
    fail("expected independent format metadata and active sizes")
  }
  assert_eq(info.formatted_size_code.value(), Some("0x0003"))
  assert_eq(info.number_lba_formats.value(), Some(6UL))
  assert_true(info.supported_formats is Value([Value("LBAFormat3"), Null, Value(""), Value("LBAFormat0")]))
  assert_eq(active.data_size_bytes.value(), Some(4096L))
  assert_eq(active.metadata_size_bytes.value(), Some(0L))
  assert_eq(seen, [uri])
}

///|
test "reported format code count and names never acquire defaults from another field" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let absent = parse_resource(uri, {}).volume()
  let unset = parse_resource(uri, { "NVMeNamespaceProperties": null }).volume()
  let other = parse_resource(uri, {
    "NVMeNamespaceProperties": {
      "LBAFormat": { "LBADataSizeBytes": 4096 },
      "LBAFormats": [{ "LBADataSizeBytes": 512 }],
    },
  }).volume()
  let empty = parse_resource(uri, {
    "NVMeNamespaceProperties": {
      "FormattedLBASize": null,
      "NumberLBAFormats": 0,
      "LBAFormatsSupported": [],
    },
  }).volume()
  assert_true(absent.nvme_lba_format_report() is Missing)
  assert_true(unset.nvme_lba_format_report() is Null)
  guard other.nvme_lba_format_report() is Value(a) &&
    empty.nvme_lba_format_report() is Value(b) else {
    fail("expected explicitly supplied namespace property objects")
  }
  assert_true(a.formatted_size_code is Missing && a.number_lba_formats is Missing && a.supported_formats is Missing)
  assert_true(b.formatted_size_code is Null && b.supported_formats is Value([]))
  assert_eq(b.number_lba_formats.value(), Some(0UL))
}
