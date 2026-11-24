///|
test "certificate service locations and enrollment expose selected metadata" {
  let service_raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#CertificateService.CertificateService",
    "@odata.type": "#CertificateService.v1_2_1.CertificateService",
    "Oem": { "Synthetic": true },
    "AutomaticCertificateEnrollment": {
      "CertificatesSupported": ["Web", "BIOS", "Web"],
      "EnrollmentTypes": ["ACME", "OEM"],
      "ServiceEnabled": true,
    },
  }
  let service = @moonredfish.parse_resource(
    "/redfish/v1/CertificateService", service_raw,
  ).certificate_service()
  assert_eq(service.resource.json, service_raw)
  assert_eq(
    service.odata_context.value(),
    Some("/redfish/v1/$metadata#CertificateService.CertificateService"),
  )
  assert_eq(
    service.odata_type.value(),
    Some("#CertificateService.v1_2_1.CertificateService"),
  )
  assert_eq(service.oem.value(), Some({ "Synthetic": true }))
  let automatic = service.automatic_certificate_enrollment
  assert_eq(
    automatic.certificates_supported.value(),
    Some(["Web", "BIOS", "Web"]),
  )
  assert_eq(automatic.enrollment_types.value(), Some(["ACME", "OEM"]))
  assert_eq(automatic.service_enabled.value(), Some(true))
  let locations_raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#CertificateLocations.CertificateLocations",
    "@odata.type": "#CertificateLocations.v1_0_4.CertificateLocations",
    "Oem": { "Synthetic": "locations" },
  }
  let locations = @moonredfish.parse_resource(
    "/redfish/v1/CertificateService/CertificateLocations", locations_raw,
  ).certificate_locations()
  assert_eq(locations.resource.json, locations_raw)
  assert_eq(
    locations.odata_context.value(),
    Some("/redfish/v1/$metadata#CertificateLocations.CertificateLocations"),
  )
  assert_eq(
    locations.odata_type.value(),
    Some("#CertificateLocations.v1_0_4.CertificateLocations"),
  )
  assert_eq(locations.oem.value(), Some({ "Synthetic": "locations" }))
}

///|
test "certificate enrollment metadata preserves unsigned boundary and enums" {
  let raw = @json.parse(
    (
      #|{"@odata.context":"/redfish/v1/$metadata#CertificateEnrollment.CertificateEnrollment","@odata.type":"#CertificateEnrollment.v1_0_1.CertificateEnrollment","Oem":{"Synthetic":true},"Enabled":true,"EnrollmentType":"ACME","EnrollmentState":{"LastOperation":"UpdateAcmeEmail","LastOperationStatus":"InProgress","LastOperationTime":"2026-01-02T03:04:05Z"},"RenewBeforeExpiryDays":18446744073709551615,"ServerURI":"https://enrollment.invalid","VerifyCertificate":true}
    ),
    preserve_number_repr=true,
  )
  let enrollment = @moonredfish.parse_resource(
    "/redfish/v1/CertificateService/CertificateEnrollments/acme", raw,
  ).certificate_enrollment()
  assert_eq(enrollment.resource.json, raw)
  assert_eq(enrollment.enabled.value(), Some(true))
  assert_eq(enrollment.enrollment_type.value(), Some("ACME"))
  assert_eq(
    enrollment.enrollment_state.last_operation.value(),
    Some("UpdateAcmeEmail"),
  )
  assert_eq(
    enrollment.enrollment_state.last_operation_status.value(),
    Some("InProgress"),
  )
  assert_eq(
    enrollment.enrollment_state.last_operation_time.value(),
    Some("2026-01-02T03:04:05Z"),
  )
  assert_eq(
    enrollment.renew_before_expiry_days.value(),
    Some(18446744073709551615UL),
  )
  assert_eq(enrollment.server_uri.value(), Some("https://enrollment.invalid"))
  assert_eq(enrollment.verify_certificate.value(), Some(true))
  assert_eq(
    enrollment.odata_type.value(),
    Some("#CertificateEnrollment.v1_0_1.CertificateEnrollment"),
  )
  assert_eq(enrollment.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    [
      @moonredfish.ACMEEnrollmentProtocolType,
      @moonredfish.SCEPEnrollmentProtocolType,
      @moonredfish.OEMEnrollmentProtocolType,
    ],
    ["ACME", "SCEP", "OEM"],
  )
  assert_eq(
    [@moonredfish.HTTP01ACMEChallengeType, @moonredfish.DNS01ACMEChallengeType],
    ["Http01", "Dns01"],
  )
  assert_eq(
    [
      @moonredfish.RenewLastOperationType,
      @moonredfish.UpdateAcmeEmailLastOperationType,
    ],
    ["Renew", "UpdateAcmeEmail"],
  )
  assert_eq(
    [
      @moonredfish.SuccessOperationStatus,
      @moonredfish.FailedOperationStatus,
      @moonredfish.InProgressOperationStatus,
      @moonredfish.UnknownOperationStatus,
    ],
    ["Success", "Failed", "InProgress", "Unknown"],
  )
}

///|
test "certificate service models use Go defaults for absent and null values" {
  for raw in ([{}, { "AutomaticCertificateEnrollment": null }] : Array[Json]) {
    let service = @moonredfish.parse_resource(
      "/redfish/v1/CertificateService", raw,
    ).certificate_service()
    let automatic = service.automatic_certificate_enrollment
    assert_true(automatic.certificates_supported is Null)
    assert_true(automatic.enrollment_types is Null)
    assert_eq(automatic.service_enabled.value(), Some(false))
    assert_eq(service.odata_context.value(), Some(""))
    assert_true(service.oem is Missing)
  }
  for raw in ([{}, { "EnrollmentState": null, "Links": null }] : Array[Json]) {
    let enrollment = @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment()
    assert_eq(enrollment.enabled.value(), Some(false))
    assert_eq(enrollment.enrollment_type.value(), Some(""))
    assert_eq(enrollment.enrollment_state.last_operation.value(), Some(""))
    assert_eq(
      enrollment.enrollment_state.last_operation_status.value(),
      Some(""),
    )
    assert_eq(enrollment.enrollment_state.last_operation_time.value(), Some(""))
    assert_true(enrollment.renew_before_expiry_days is Null)
    assert_eq(enrollment.server_uri.value(), Some(""))
    assert_eq(enrollment.verify_certificate.value(), Some(false))
  }
  let locations = @moonredfish.parse_resource("/redfish/v1/Locations", {}).certificate_locations()
  assert_eq(locations.odata_context.value(), Some(""))
  assert_eq(locations.odata_type.value(), Some(""))
  assert_true(locations.oem is Missing)
}

///|
test "certificate service models reject selected malformed fields" {
  let reads : Array[() -> Unit raise Error] = [
    fn() raise {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/CertificateService", {
          "AutomaticCertificateEnrollment": { "ServiceEnabled": 1 },
        }).certificate_service(),
      )
    },
    fn() raise {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/Locations", {
          "@odata.type": false,
        }).certificate_locations(),
      )
    },
    fn() raise {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/Enrollment", {
          "RenewBeforeExpiryDays": -1,
        }).certificate_enrollment(),
      )
    },
    fn() raise {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/Enrollment", { "Links": 1 }).certificate_enrollment(),
      )
    },
  ]
  for read in reads {
    assert_true(
      try {
        read()
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
async test "empty certificate service and enrollment links perform no reads" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let service = @moonredfish.parse_resource("/redfish/v1/CertificateService", {}).certificate_service()
  assert_true(service.certificate_enrollments(client) is Null)
  assert_true(service.certificate_locations(client) is Null)
  assert_true(service.enrollment_ca_certificates(client) is Null)
  let enrollment = @moonredfish.parse_resource("/redfish/v1/Enrollment", {}).certificate_enrollment()
  let certificates = enrollment.ca_certificates(client)
  assert_true(certificates.items is Null && certificates.failures.is_empty())
  assert_true(enrollment.enrolled_certificate(client) is Null)
  assert_true(enrollment.enrolled_certificate_location(client) is Null)
  let locations = @moonredfish.parse_resource("/redfish/v1/Locations", {}).certificate_locations()
  let located = locations.certificates(client)
  assert_true(located.items is Null && located.failures.is_empty())
}

///|
async test "typed certificate service resolved links consume inline values independently" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let service = @moonredfish.parse_resource("/redfish/v1/CertificateService", {
    "CertificateEnrollments": {
      "Id": "InlineEnrollment",
      "EnrollmentType": "ACME",
      "Enabled": true,
    },
    "CertificateLocations": {
      "Id": "InlineLocations",
      "@odata.type": "#CertificateLocations.v1_0_4.CertificateLocations",
    },
    "EnrollmentCACertificates": {
      "Id": "InlineCertificate",
      "CertificateString": "synthetic",
    },
  }).certificate_service()
  let copy = service
  guard service.certificate_enrollments(client) is Value(enrollment) else {
    fail("expected inline enrollment")
  }
  assert_eq(enrollment.resource.id, Some("InlineEnrollment"))
  assert_eq(enrollment.enrollment_type.value(), Some("ACME"))
  guard service.certificate_locations(client) is Value(locations) else {
    fail("expected inline locations")
  }
  assert_eq(locations.resource.id, Some("InlineLocations"))
  guard service.enrollment_ca_certificates(client) is Value(certificate) else {
    fail("expected inline certificate")
  }
  assert_eq(certificate.certificate_string.value(), Some("synthetic"))
  assert_true(copy.certificate_enrollments(client) is Null)
  assert_true(copy.certificate_locations(client) is Null)
  assert_true(copy.enrollment_ca_certificates(client) is Null)
}

///|
async test "typed certificate service direct GET preserves raw bytes and budget" {
  let body = "{\"Id\":\"CertificateService\",\"AutomaticCertificateEnrollment\":{\"ServiceEnabled\":true}}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let service = client.get_certificate_service(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    assert_eq(service.resource.id, Some("CertificateService"))
    assert_eq(
      service.automatic_certificate_enrollment.service_enabled.value(),
      Some(true),
    )
    assert_eq(service.resource.raw_data(), @utf8.encode(body))
  })
  let oversized = "{\"Oem\":{\"synthetic\":\"this certificate service response exceeds the selected total byte budget\"}}"
  with_account_service_response(oversized, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(
          client.get_certificate_locations(
            "/redfish/v1/AccountServiceBudgetTest",
          ),
        )
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
  with_account_service_response("{}", 300, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      operation_timeout_ms=50,
    )
    assert_true(
      try {
        ignore(
          client.get_certificate_enrollment(
            "/redfish/v1/AccountServiceBudgetTest",
          ),
        )
        false
      } catch {
        @moonredfish.OperationTimeout => true
        _ => false
      },
    )
  })
}
