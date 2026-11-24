///|
test "key service exposes metadata and Go defaults" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#KeyService.KeyService",
    "@odata.type": "#KeyService.v1_0_1.KeyService",
    "Oem": { "Synthetic": true },
    "NVMeoFKeyPolicies": { "@odata.id": "/redfish/v1/KeyService/Policies" },
    "NVMeoFSecrets": { "href": "/redfish/v1/KeyService/Secrets" },
  }
  let service = @moonredfish.parse_resource("/redfish/v1/KeyService", raw).key_service()
  assert_eq(service.resource.json, raw)
  assert_eq(
    service.odata_context.value(),
    Some("/redfish/v1/$metadata#KeyService.KeyService"),
  )
  assert_eq(service.odata_type.value(), Some("#KeyService.v1_0_1.KeyService"))
  assert_eq(service.oem.value(), Some({ "Synthetic": true }))
  for
    raw in (
      [
        {},
        { "NVMeoFKeyPolicies": null, "NVMeoFSecrets": null },
        { "NVMeoFKeyPolicies": true, "NVMeoFSecrets": 1 },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/KeyService", raw).key_service()
    assert_eq(service.odata_context.value(), Some(""))
    assert_eq(service.odata_type.value(), Some(""))
    assert_true(service.oem is Missing)
  }
}

///|
async test "empty key service links return nil without requests" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        { "NVMeoFKeyPolicies": null, "NVMeoFSecrets": null },
        {
          "NVMeoFKeyPolicies": { "@odata.id": "", "href": "" },
          "NVMeoFSecrets": { "@odata.id": "", "href": "" },
        },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/KeyService", raw).key_service()
    let policies = service.nvmeof_key_policies(client)
    let secrets = service.nvmeof_secrets(client)
    assert_true(policies.items is Null && policies.failures.is_empty())
    assert_true(secrets.items is Null && secrets.failures.is_empty())
  }
}

///|
async test "key service direct collection and budget reads" {
  let body = "{\"Id\":\"KeyService\",\"@odata.type\":\"#KeyService.v1_0_1.KeyService\",\"Oem\":{\"Synthetic\":true}}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let service = client.get_key_service("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(service.resource.id, Some("KeyService"))
    assert_eq(service.oem.value(), Some({ "Synthetic": true }))
    assert_eq(service.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"@odata.type\":\"#KeyService.v1_0_1.KeyService\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_key_services(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline service")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].resource.id, Some("inline"))
      assert_true(result.failures.is_empty())
    },
  )
  let oversized = "{\"Oem\":{\"synthetic\":\"this key service response exceeds the selected total byte budget\"}}"
  with_account_service_response(oversized, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(client.get_key_service("/redfish/v1/AccountServiceBudgetTest"))
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}
