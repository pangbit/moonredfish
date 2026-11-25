///|
async test "volume operation rows retain wire order and do not follow related registries" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Operations": [
            {
              "Operation": "Rebuild",
              "OperationName": "Legacy name",
              "PercentageComplete": 0,
              "AssociatedFeaturesRegistry": { "@odata.id": uri + "/unrequested-detail" },
            },
            { "OperationName": "Old scrub", "PercentageComplete": null },
            { "Operation": "VendorWork", "PercentageComplete": 101 },
          ],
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
  guard volume.operation_observations() is Value([first, second, last]) else {
    fail("expected three distinct reported operation observations")
  }
  assert_eq(first.operation_type.value(), Some("Rebuild"))
  assert_eq(first.legacy_name.value(), Some("Legacy name"))
  assert_eq(first.percentage_complete.value(), Some(0L))
  assert_true(second.operation_type is Missing)
  assert_eq(second.legacy_name.value(), Some("Old scrub"))
  assert_true(second.percentage_complete is Null)
  assert_eq(last.operation_type.value(), Some("VendorWork"))
  assert_eq(last.percentage_complete.value(), Some(101L))
  assert_eq(seen, [uri])
}

///|
test "missing volume operations do not mean an empty reported list" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let missing = parse_resource(uri, {}).volume()
  let unset = parse_resource(uri, { "Operations": null }).volume()
  let empty = parse_resource(uri, { "Operations": [] }).volume()
  let one = parse_resource(uri, {
    "Operations": [{ "Operation": null, "OperationName": "" }],
  }).volume()
  assert_true(missing.operation_observations() is Missing)
  assert_true(unset.operation_observations() is Null)
  assert_true(empty.operation_observations() is Value([]))
  guard one.operation_observations() is Value([row]) else {
    fail("expected the reported operation row")
  }
  assert_true(row.operation_type is Null)
  assert_eq(row.legacy_name.value(), Some(""))
  assert_true(row.percentage_complete is Missing)
}
