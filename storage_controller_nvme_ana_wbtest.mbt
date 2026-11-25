///|
async test "ANA reports preserve repeated volume references and a null row without requesting targets" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let volume = "/redfish/v1/Systems/node/Storage/array/Volumes/declared"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "NVMeControllerProperties": {
            "ANACharacteristics": [
              { "AccessState": "Optimized", "Volume": { "@odata.id": Json::string(volume) } },
              null,
              { "AccessState": "VendorState", "Volume": { "@odata.id": Json::string(volume) } },
            ],
          },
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
  guard controller.nvme_ana_observations() is Value([Value(first), Null, Value(last)]) else {
    fail("expected ordered ANA report rows with a nullable entry")
  }
  assert_eq([first.volume_uri.value(), last.volume_uri.value()], [Some(volume), Some(volume)])
  assert_eq(first.access_state.value(), Some("Optimized"))
  assert_eq(last.access_state.value(), Some("VendorState"))
  assert_eq(seen, [uri])
}

///|
test "ANA row scope distinguishes null empty and absent without assuming access" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let missing = parse_resource(uri, {
    "ANACharacteristics": [{ "AccessState": "Optimized" }],
  }).storage_controller()
  let unset = parse_resource(uri, {
    "NVMeControllerProperties": { "ANACharacteristics": null },
  }).storage_controller()
  let counted = parse_resource(uri, {
    "NVMeControllerProperties": { "ANACharacteristics": [{ "AccessState": null }, {}] },
  }).storage_controller()
  assert_true(missing.nvme_ana_observations() is Missing)
  assert_true(unset.nvme_ana_observations() is Null)
  guard counted.nvme_ana_observations() is Value([Value(first), Value(second)]) else {
    fail("expected both reported entries, including the empty object")
  }
  assert_true(first.access_state is Null && first.volume_uri is Missing)
  assert_true(second.access_state is Missing && second.volume_uri is Missing)
}
