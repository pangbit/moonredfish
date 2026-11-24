///|
fn certificate_service_oem(field : @moonredfish.Field[Json]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) => { "state": "value", "value": value }
  }
}

///|
fn certificate_service_json(item : @moonredfish.CertificateService) -> Json {
  let automatic = item.automatic_certificate_enrollment
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "ODataContext": parity_value(item.odata_context),
    "ODataType": parity_value(item.odata_type),
    "Oem": certificate_service_oem(item.oem),
    "AutomaticCertificateEnrollment": {
      "CertificatesSupported": account_strings(automatic.certificates_supported),
      "EnrollmentTypes": account_strings(automatic.enrollment_types),
      "ServiceEnabled": parity_value(automatic.service_enabled),
    },
  }
}

///|
fn certificate_locations_json(item : @moonredfish.CertificateLocations) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "ODataContext": parity_value(item.odata_context),
    "ODataType": parity_value(item.odata_type),
    "Oem": certificate_service_oem(item.oem),
  }
}

///|
fn certificate_enrollment_json(
  item : @moonredfish.CertificateEnrollment,
) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "ODataContext": parity_value(item.odata_context),
    "ODataType": parity_value(item.odata_type),
    "Oem": certificate_service_oem(item.oem),
    "Enabled": parity_value(item.enabled),
    "EnrollmentType": parity_value(item.enrollment_type),
    "ACME": {
      "ChallengeType": parity_value(item.acme.challenge_type),
      "EABKeyId": parity_value(item.acme.eab_key_id),
      "Email": parity_value(item.acme.email),
    },
    "CSRParameters": {
      "AlternativeNames": account_strings(item.csr_parameters.alternative_names),
      "City": parity_value(item.csr_parameters.city),
      "CommonName": parity_value(item.csr_parameters.common_name),
      "ContactPerson": parity_value(item.csr_parameters.contact_person),
      "Country": parity_value(item.csr_parameters.country),
      "Email": parity_value(item.csr_parameters.email),
      "GivenName": parity_value(item.csr_parameters.given_name),
      "Initials": parity_value(item.csr_parameters.initials),
      "KeyBitLength": policy_signed_json(item.csr_parameters.key_bit_length),
      "KeyCurveId": parity_value(item.csr_parameters.key_curve_id),
      "KeyPairAlgorithm": parity_value(item.csr_parameters.key_pair_algorithm),
      "KeyUsage": account_strings(item.csr_parameters.key_usage),
      "Organization": parity_value(item.csr_parameters.organization),
      "OrganizationalUnit": parity_value(
        item.csr_parameters.organizational_unit,
      ),
      "State": parity_value(item.csr_parameters.state),
      "Surname": parity_value(item.csr_parameters.surname),
      "UnstructuredName": parity_value(item.csr_parameters.unstructured_name),
    },
    "EnrollmentState": {
      "LastOperation": parity_value(item.enrollment_state.last_operation),
      "LastOperationStatus": parity_value(
        item.enrollment_state.last_operation_status,
      ),
      "LastOperationTime": parity_value(
        item.enrollment_state.last_operation_time,
      ),
    },
    "RenewBeforeExpiryDays": policy_unsigned_json(item.renew_before_expiry_days),
    "ServerURI": parity_value(item.server_uri),
    "VerifyCertificate": parity_value(item.verify_certificate),
  }
}

///|
fn linked_certificate_json(item : @moonredfish.Certificate) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "CertificateString": parity_value(item.certificate_string),
  }
}

///|
fn[T] certificate_singleton_json(
  field : @moonredfish.Field[T],
  project : (T) -> Json,
) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(item) => { "state": "value", "value": project(item) }
  }
}

///|
async fn certificate_service_resolved_observation(
  client : @moonredfish.Client,
  service : @moonredfish.CertificateService,
  kind : String,
) -> Json {
  try {
    let value = match kind {
      "service_enrollments" =>
        certificate_singleton_json(
          service.certificate_enrollments(client),
          certificate_enrollment_json,
        )
      "service_locations" =>
        certificate_singleton_json(
          service.certificate_locations(client),
          certificate_locations_json,
        )
      "service_ca" =>
        certificate_singleton_json(
          service.enrollment_ca_certificates(client),
          linked_certificate_json,
        )
      _ => fail("unexpected certificate service link")
    }
    { "ok": true, "error": "", "value": value }
  } catch {
    @moonredfish.InvalidResponse(_) =>
      { "ok": false, "error": "invalid_response", "value": null }
    @moonredfish.InvalidPath =>
      { "ok": false, "error": "invalid_path", "value": null }
    @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
      { "ok": false, "error": "http", "value": null }
    _ => fail("unexpected certificate service link error")
  }
}

///|
async fn certificate_service_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/CertificateServiceReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("certificate service manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("certificate service case")
    }
    if ["service_enrollments", "service_locations", "service_ca"].contains(kind) {
      let service = c.get_certificate_service(uri)
      let calls = []
      for _ in 0..<2 {
        calls.push(certificate_service_resolved_observation(c, service, kind))
      }
      out[id] = { "calls": @json.to_json(calls) }
      continue
    }
    out[id] = try {
      match kind {
        "service" =>
          {
            "ok": true,
            "error": "",
            "value": certificate_service_json(c.get_certificate_service(uri)),
          }
        "locations" =>
          {
            "ok": true,
            "error": "",
            "value": certificate_locations_json(
              c.get_certificate_locations(uri),
            ),
          }
        "enrollment" =>
          {
            "ok": true,
            "error": "",
            "value": certificate_enrollment_json(
              c.get_certificate_enrollment(uri),
            ),
          }
        "service_collection" =>
          typed_collection_json(
            c.list_referenced_certificate_services(uri),
            certificate_service_json,
          )
        "locations_collection" =>
          typed_collection_json(
            c.list_referenced_certificate_locations(uri),
            certificate_locations_json,
          )
        "enrollment_collection" =>
          typed_collection_json(
            c.list_referenced_certificate_enrollments(uri),
            certificate_enrollment_json,
          )
        "enrollment_ca" => {
          let enrollment = c.get_certificate_enrollment(uri)
          typed_collection_json(
            enrollment.ca_certificates(c),
            linked_certificate_json,
          )
        }
        "enrolled_certificate" | "enrolled_location" => {
          let enrollment = c.get_certificate_enrollment(uri)
          let value = if kind == "enrolled_certificate" {
            enrollment.enrolled_certificate(c)
          } else {
            enrollment.enrolled_certificate_location(c)
          }
          {
            "ok": true,
            "error": "",
            "value": certificate_singleton_json(value, linked_certificate_json),
          }
        }
        "located" => {
          let locations = c.get_certificate_locations(uri)
          typed_collection_json(
            locations.certificates(c),
            linked_certificate_json,
          )
        }
        _ => fail("unexpected certificate service operation")
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected certificate service error")
    }
  }
  { "cases": @json.to_json(out) }
}
