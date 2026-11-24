///|
test "secure boot database metadata reset enum and defaults" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#SecureBootDatabase.SecureBootDatabase",
    "@odata.type": "#SecureBootDatabase.v1_0_3.SecureBootDatabase",
    "Oem": { "Synthetic": true },
    "DatabaseId": "PK",
  }
  let database = @moonredfish.parse_resource("/redfish/v1/Databases/PK", raw).secure_boot_database()
  assert_eq(database.resource.json, raw)
  assert_eq(database.database_id.value(), Some("PK"))
  assert_eq(
    database.odata_context.value(),
    Some("/redfish/v1/$metadata#SecureBootDatabase.SecureBootDatabase"),
  )
  assert_eq(
    database.odata_type.value(),
    Some("#SecureBootDatabase.v1_0_3.SecureBootDatabase"),
  )
  assert_eq(database.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    @moonredfish.ResetAllKeysToDefaultSecureBootDatabaseResetKeysType,
    "ResetAllKeysToDefault",
  )
  assert_eq(
    @moonredfish.DeleteAllKeysSecureBootDatabaseResetKeysType,
    "DeleteAllKeys",
  )
  let future = @moonredfish.parse_resource("/redfish/v1/Databases/future", {
    "DatabaseId": "FutureDatabase",
  }).secure_boot_database()
  assert_eq(future.database_id.value(), Some("FutureDatabase"))
  for raw in ([{ "@odata.type": false }, { "DatabaseId": 1 }] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Databases/PK", raw).secure_boot_database(),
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
async test "empty database links and direct collection reads" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let database = @moonredfish.parse_resource("/redfish/v1/Databases/PK", {}).secure_boot_database()
  let certificates = database.certificates(client)
  let signatures = database.signatures(client)
  assert_true(certificates.items is Null && certificates.failures.is_empty())
  assert_true(signatures.items is Null && signatures.failures.is_empty())
  let body = "{\"Id\":\"PK\",\"@odata.type\":\"#SecureBootDatabase.v1_0_3.SecureBootDatabase\",\"DatabaseId\":\"PK\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let database = client.get_secure_boot_database(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    assert_eq(database.database_id.value(), Some("PK"))
    assert_eq(database.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"DatabaseId\":\"KEK\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_secure_boot_databases(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline database")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].database_id.value(), Some("KEK"))
      assert_true(result.failures.is_empty())
    },
  )
}

///|
async test "typed database certificate and signature navigation stays separate" {
  let certificates_path = "/redfish/v1/Databases/PK/Certificates"
  let signatures_path = "/redfish/v1/Databases/PK/Signatures"
  let database = @moonredfish.parse_resource("/redfish/v1/Databases/PK", {
    "Certificates": { "@odata.id": @json.to_json(certificates_path) },
    "Signatures": { "@odata.id": @json.to_json(signatures_path) },
  }).secure_boot_database()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[certificates_path] = (
    200, "{\"Members\":[{\"Id\":\"certificate\",\"CertificateString\":\"synthetic-certificate\"}]}",
  )
  routes[signatures_path] = (
    200, "{\"Members\":[{\"Id\":\"signature\",\"SignatureString\":\"synthetic-signature\",\"SignatureType\":\"EFI_CERT_SHA256_GUID\",\"SignatureTypeRegistry\":\"UEFI\"}]}",
  )
  with_query_routes(routes, [certificates_path, signatures_path], async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let certificates = database.certificates(client)
    let signatures = database.signatures(client)
    guard certificates.items is Value(certificate_items) else {
      fail("expected certificate")
    }
    guard signatures.items is Value(signature_items) else {
      fail("expected signature")
    }
    assert_eq(certificate_items.map(item => item.resource.id), [
      Some("certificate"),
    ])
    assert_eq(signature_items.map(item => item.resource.id), [Some("signature")])
    assert_eq(
      signature_items[0].signature_type.value(),
      Some("EFI_CERT_SHA256_GUID"),
    )
    assert_eq(signature_items[0].signature_type_registry.value(), Some("UEFI"))
    assert_true(
      certificates.failures.is_empty() && signatures.failures.is_empty(),
    )
  })
}
