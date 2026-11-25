///|
async test "namespace feature flags never imply active provisioning or visit related devices" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Capacity": { "IsThinProvisioned": false },
          "NVMeNamespaceProperties": {
            "SupportsIOPerformanceHints": true,
            "NamespaceFeatures": {
              "SupportsAtomicTransactionSize": true,
              "SupportsDeallocatedOrUnwrittenLBError": false,
              "SupportsIOPerformanceHints": null,
              "SupportsNGUIDReuse": false,
              "SupportsThinProvisioning": true,
            },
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
  guard volume.nvme_namespace_features() is Value(features) &&
    volume.capacity_breakdown() is Value(capacity) else {
    fail("expected separate capability and usage observations")
  }
  assert_eq(features.supports_atomic_transaction_size.value(), Some(true))
  assert_eq(features.supports_deallocated_or_unwritten_lb_error.value(), Some(false))
  assert_true(features.supports_io_performance_hints is Null)
  assert_eq(features.supports_nguid_reuse.value(), Some(false))
  assert_eq(features.supports_thin_provisioning.value(), Some(true))
  assert_eq(capacity.is_thin_provisioned.value(), Some(false))
  assert_eq(seen, [uri])
}

///|
test "top-level lookalikes do not supply an absent or null namespace feature set" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let missing = parse_resource(uri, {
    "NamespaceFeatures": { "SupportsThinProvisioning": true },
    "NVMeNamespaceProperties": { "SupportsIOPerformanceHints": true },
  }).volume()
  let unset = parse_resource(uri, {
    "NVMeNamespaceProperties": { "NamespaceFeatures": null },
  }).volume()
  let empty = parse_resource(uri, {
    "NVMeNamespaceProperties": { "NamespaceFeatures": {} },
  }).volume()
  assert_true(missing.nvme_namespace_features() is Missing)
  assert_true(unset.nvme_namespace_features() is Null)
  guard empty.nvme_namespace_features() is Value(features) else {
    fail("expected an explicitly supplied empty feature object")
  }
  assert_true(features.supports_thin_provisioning is Missing && features.supports_io_performance_hints is Missing)
}
