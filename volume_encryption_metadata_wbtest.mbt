///|
async test "volume encryption flag and type names are separate read-only observations" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Encrypted": false,
          "EncryptionTypes": [
            "NativeDriveEncryption", "VendorType", "NativeDriveEncryption",
          ],
          "Links": { "ProvidingStoragePool": { "@odata.id": uri + "/unrequested-pool" } },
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
  assert_eq(volume.encrypted().value(), Some(false))
  assert_eq(volume.encryption_types().value(), Some([
    "NativeDriveEncryption", "VendorType", "NativeDriveEncryption",
  ]))
  assert_eq(seen, [uri])
}

///|
test "a reported list never supplies an absent or null encryption flag" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let absent = parse_resource(uri, {
    "EncryptionTypes": ["ControllerAssisted"],
  }).volume()
  let unset = parse_resource(uri, {
    "Encrypted": null,
    "EncryptionTypes": null,
  }).volume()
  let empty = parse_resource(uri, {
    "Encrypted": true,
    "EncryptionTypes": [],
  }).volume()
  assert_true(absent.encrypted() is Missing)
  assert_eq(absent.encryption_types().value(), Some(["ControllerAssisted"]))
  assert_true(unset.encrypted() is Null && unset.encryption_types() is Null)
  assert_eq(empty.encrypted().value(), Some(true))
  assert_eq(empty.encryption_types().value(), Some([]))
  assert_true(parse_resource(uri, {}).volume().encryption_types() is Missing)
}
