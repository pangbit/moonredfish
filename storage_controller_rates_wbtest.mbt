///|
async test "storage controller rate reports preserve zero with no volume or operation request" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ControllerRates": {
            "ConsistencyCheckRatePercent": 0,
            "RebuildRatePercent": 35,
            "TransformationRatePercent": null,
          },
          "Links": { "Volumes": [{ "@odata.id": uri + "/unrequested-volume" }] },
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
  let controller = client.get(uri).storage_controller()
  guard controller.controller_rates() is Value(rates) else {
    fail("expected reported controller resource shares")
  }
  assert_eq(rates.consistency_check_rate_percent.value(), Some(0UL))
  assert_eq(rates.rebuild_rate_percent.value(), Some(35UL))
  assert_true(rates.transformation_rate_percent is Null)
  assert_eq(seen, [uri])
}

///|
test "top-level progress does not populate missing or null controller rate reports" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let missing = parse_resource(uri, {
    "RebuildRatePercent": 70,
    "Operations": [{ "Operation": "Rebuild", "PercentageComplete": 61 }],
  }).storage_controller()
  let unset = parse_resource(uri, { "ControllerRates": null }).storage_controller()
  let partial = parse_resource(uri, {
    "ControllerRates": { "TransformationRatePercent": 15 },
  }).storage_controller()
  assert_true(missing.controller_rates() is Missing)
  assert_true(unset.controller_rates() is Null)
  guard partial.controller_rates() is Value(rates) else {
    fail("expected the supplied partial rate object")
  }
  assert_true(rates.consistency_check_rate_percent is Missing && rates.rebuild_rate_percent is Missing)
  assert_eq(rates.transformation_rate_percent.value(), Some(15UL))
}
