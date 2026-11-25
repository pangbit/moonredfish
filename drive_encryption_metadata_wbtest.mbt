///|
async test "drive encryption status and ability remain separate for each scoped drive" {
  let a = "/redfish/v1/StorageServices/site/Drives/B"
  let b = "/redfish/v1/Chassis/rack/Drives/B"
  let archive = Client::from_inventory(
    Map([
      (
        a,
        {
          "Id": "B",
          "EncryptionAbility": "SelfEncryptingDrive",
          "EncryptionStatus": "Unecrypted",
          "Links": { "Volumes": [{ "@odata.id": a + "/unrequested-volume" }] },
        },
      ),
      (
        b,
        {
          "Id": "B",
          "EncryptionAbility": "VendorAbility",
          "EncryptionStatus": "Locked",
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
  let first = client.get(a).drive()
  let second = client.get(b).drive()
  assert_eq(first.encryption_ability().value(), Some("SelfEncryptingDrive"))
  assert_eq(first.encryption_status().value(), Some("Unecrypted"))
  assert_eq(second.encryption_ability().value(), Some("VendorAbility"))
  assert_eq(second.encryption_status().value(), Some("Locked"))
  assert_eq(seen, [a, b])
}

///|
test "reported encryption capability cannot fill in a missing or null drive status" {
  let uri = "/redfish/v1/StorageServices/site/Drives/B"
  let absent = parse_resource(uri, { "EncryptionAbility": "SelfEncryptingDrive" }).drive()
  let unset = parse_resource(uri, {
    "EncryptionAbility": null,
    "EncryptionStatus": null,
  }).drive()
  let empty = parse_resource(uri, { "EncryptionStatus": "" }).drive()
  assert_true(absent.encryption_status() is Missing)
  assert_true(unset.encryption_ability() is Null && unset.encryption_status() is Null)
  assert_true(empty.encryption_ability() is Missing)
  assert_eq(empty.encryption_status().value(), Some(""))
}
