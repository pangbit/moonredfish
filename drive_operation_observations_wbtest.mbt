///|
async test "drive operation rows preserve requested order without reading a related task" {
  let uri = "/redfish/v1/Chassis/rack/Drives/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Operations": [
            {
              "Operation": "Rebuild",
              "OperationName": "Reported earlier name",
              "PercentageComplete": 0,
              "AssociatedTask": { "@odata.id": "/redfish/v1/TaskService/Tasks/unrequested" },
            },
            { "OperationName": "Legacy verify", "PercentageComplete": null },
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
  let drive = client.get(uri).drive()
  guard drive.operation_observations() is Value([first, second, last]) else {
    fail("expected three observed drive operation rows")
  }
  assert_eq(first.operation_type.value(), Some("Rebuild"))
  assert_eq(first.legacy_name.value(), Some("Reported earlier name"))
  assert_eq(first.percentage_complete.value(), Some(0UL))
  assert_true(second.operation_type is Missing)
  assert_eq(second.legacy_name.value(), Some("Legacy verify"))
  assert_true(second.percentage_complete is Null)
  assert_eq(last.operation_type.value(), Some("VendorWork"))
  assert_eq(last.percentage_complete.value(), Some(101UL))
  assert_eq(seen, [uri])
}

///|
test "drive operation array presence is separate and counter uses an unsigned wire integer" {
  let uri = "/redfish/v1/Chassis/rack/Drives/B"
  let missing = parse_resource(uri, {}).drive()
  let unset = parse_resource(uri, { "Operations": null }).drive()
  let empty = parse_resource(uri, { "Operations": [] }).drive()
  let invalid = parse_resource(uri, {
    "Operations": [{ "PercentageComplete": -1 }],
  }).drive()
  assert_true(missing.operation_observations() is Missing)
  assert_true(unset.operation_observations() is Null)
  assert_true(empty.operation_observations() is Value([]))
  try invalid.operation_observations() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected negative progress to fail the unsigned wire contract")
  }
}
