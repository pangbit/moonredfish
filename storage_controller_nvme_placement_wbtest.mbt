///|
async test "NVMe namespace limit and placement flags remain independent without attachment reads" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "NVMeControllerProperties": {
            "MaxAttachedNamespaces": 0,
            "NVMeControllerAttributes": {
              "ReportsNamespaceGranularity": true,
              "SupportsNVMSets": false,
              "SupportsEnduranceGroups": null,
            },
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
  assert_eq(controller.nvme_max_attached_namespaces().value(), Some(0UL))
  guard controller.nvme_placement_capabilities() is Value(info) else {
    fail("expected the controller's placement capabilities")
  }
  assert_eq(info.reports_namespace_granularity.value(), Some(true))
  assert_eq(info.supports_nvm_sets.value(), Some(false))
  assert_true(info.supports_endurance_groups is Null)
  assert_eq(seen, [uri])
}

///|
test "a namespace limit and controller capabilities are not inferred across objects" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let missing = parse_resource(uri, {
    "MaxAttachedNamespaces": 99,
    "NVMeControllerAttributes": { "SupportsNVMSets": true },
  }).storage_controller()
  let unset = parse_resource(uri, { "NVMeControllerProperties": null }).storage_controller()
  let limit = parse_resource(uri, {
    "NVMeControllerProperties": { "MaxAttachedNamespaces": 64 },
  }).storage_controller()
  assert_true(missing.nvme_max_attached_namespaces() is Missing)
  assert_true(missing.nvme_placement_capabilities() is Missing)
  assert_true(unset.nvme_max_attached_namespaces() is Null)
  assert_true(unset.nvme_placement_capabilities() is Null)
  assert_eq(limit.nvme_max_attached_namespaces().value(), Some(64UL))
  assert_true(limit.nvme_placement_capabilities() is Missing)
}
