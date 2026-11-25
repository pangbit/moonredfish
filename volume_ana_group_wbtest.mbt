///|
async test "the volume's ANA group number is read without casting it or resolving other resources" {
  let a = "/redfish/v1/StorageServices/site/Volumes/B"
  let b = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        a,
        {
          "ALUA": { "ANAGroupId": 7.25 },
          "Links": { "Controllers": [{ "@odata.id": a + "/unrequested-controller" }] },
        },
      ),
      (b, { "ALUA": { "ANAGroupId": 0 } }),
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
  let first = client.get(a).volume()
  let second = client.get(b).volume()
  assert_eq(first.ana_group_id().value(), Some(7.25))
  assert_eq(second.ana_group_id().value(), Some(0.0))
  assert_eq(seen, [a, b])
}

///|
test "ANA group name and number never fall back to volume or root fields" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let missing = parse_resource(uri, { "ANAGroupId": 12 }).volume()
  let unset = parse_resource(uri, { "ALUA": { "ANAGroupId": null } }).volume()
  let omitted = parse_resource(uri, { "ALUA": {} }).volume()
  assert_true(missing.ana_group_id() is Missing)
  assert_true(unset.ana_group_id() is Null)
  assert_true(omitted.ana_group_id() is Missing)
}
