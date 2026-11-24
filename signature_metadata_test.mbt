///|
test "signature metadata enum defaults and malformed fields" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#Signature.Signature",
    "@odata.type": "#Signature.v1_0_3.Signature",
    "Oem": { "Synthetic": true },
    "SignatureString": "synthetic-signature",
    "SignatureType": "EFI_CERT_SHA256_GUID",
    "SignatureTypeRegistry": "UEFI",
    "UefiSignatureOwner": "synthetic-owner",
  }
  let signature = @moonredfish.parse_resource("/redfish/v1/Signatures/1", raw).signature()
  assert_eq(signature.resource.json, raw)
  assert_eq(signature.signature_string.value(), Some("synthetic-signature"))
  assert_eq(signature.signature_type.value(), Some("EFI_CERT_SHA256_GUID"))
  assert_eq(
    signature.signature_type_registry.value(),
    Some(@moonredfish.UEFISignatureTypeRegistry),
  )
  assert_eq(signature.uefi_signature_owner.value(), Some("synthetic-owner"))
  assert_eq(
    signature.odata_context.value(),
    Some("/redfish/v1/$metadata#Signature.Signature"),
  )
  assert_eq(signature.odata_type.value(), Some("#Signature.v1_0_3.Signature"))
  assert_eq(signature.oem.value(), Some({ "Synthetic": true }))
  let null = @moonredfish.parse_resource("/redfish/v1/Signatures/null", {
    "SignatureString": null,
    "Oem": null,
  }).signature()
  assert_true(null.signature_string is Null && null.oem is Null)
  let future = @moonredfish.parse_resource("/redfish/v1/Signatures/future", {
    "SignatureTypeRegistry": "FutureRegistry",
  }).signature()
  assert_eq(future.signature_type_registry.value(), Some("FutureRegistry"))
  for
    raw in (
      [{ "@odata.type": false }, { "SignatureTypeRegistry": 1 }] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Signatures/1", raw).signature(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
async test "signature direct reads raw bytes and empty collection" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let empty = client.list_referenced_signatures("")
  assert_true(empty.items is Null && empty.failures.is_empty())
  let body = "{\"Id\":\"1\",\"@odata.type\":\"#Signature.v1_0_3.Signature\",\"SignatureTypeRegistry\":\"UEFI\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let signature = client.get_signature("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(signature.signature_type_registry.value(), Some("UEFI"))
    assert_eq(signature.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"SignatureType\":\"FutureType\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_signatures(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline signature")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].signature_type.value(), Some("FutureType"))
      assert_true(result.failures.is_empty())
    },
  )
}

///|
async test "signature collection preserves duplicates and partial results" {
  let collection = "/redfish/v1/Signatures"
  let first = collection + "/1"
  let denied = collection + "/denied"
  let routes : Map[String, (Int32, String)] = Map([])
  routes[collection] = (
    200,
    "{\"Members\":[{\"Id\":\"inline\",\"SignatureTypeRegistry\":\"UEFI\"},{\"@odata.id\":\"" +
    first +
    "\"},{\"@odata.id\":\"" +
    denied +
    "\"},{\"@odata.id\":\"" +
    first +
    "\"}]}",
  )
  routes[first] = (200, "{\"Id\":\"1\",\"SignatureString\":\"synthetic\"}")
  routes[denied] = (403, "{}")
  with_query_routes(routes, [collection, first, denied, first], async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = client.list_referenced_signatures(collection)
    guard result.items is Value(items) else { fail("expected signature items") }
    assert_eq(items.map(item => item.resource.id), [
      Some("inline"),
      Some("1"),
      Some("1"),
    ])
    assert_eq(result.failures.keys().collect(), [denied])
  })
}
