///|
async test "file-system capabilities keep reported order names null and empty without checking a share" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "AccessCapabilities": ["Read", null, "", "VendorCapability", "Read"],
          "CharacterCodeSet": ["UTF_8", "Unicode", null],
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
  assert_true(
    fs.access_capabilities()
    is Value(
      [Value("Read"), Null, Value(""), Value("VendorCapability"), Value("Read")]
    ),
  )
  assert_true(
    fs.character_code_sets() is Value([Value("UTF_8"), Value("Unicode"), Null]),
  )
  assert_eq(seen, [uri])
}

///|
test "absent null and empty capability lists are distinct and a malformed entry is field-local" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let missing = parse_resource(uri, {}).file_system()
  let reported = parse_resource(uri, {
    "AccessCapabilities": [],
    "CharacterCodeSet": null,
  }).file_system()
  let invalid = parse_resource(uri, {
    "AccessCapabilities": [true],
    "CharacterCodeSet": ["ASCII"],
  }).file_system()
  assert_true(missing.access_capabilities() is Missing)
  assert_true(missing.character_code_sets() is Missing)
  assert_true(reported.access_capabilities() is Value([]))
  assert_true(reported.character_code_sets() is Null)
  let rejected = try invalid.access_capabilities() catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
  assert_true(invalid.character_code_sets() is Value([Value("ASCII")]))
}
