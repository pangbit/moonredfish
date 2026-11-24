///|
test "ACME and CSR non-secret metadata match GoFish values" {
  let raw : Json = {
    "ACME": {
      "ChallengeType": "Dns01",
      "EABKey": null,
      "EABKeyId": "synthetic-key-id",
      "Email": "acme@example.invalid",
    },
    "CSRParameters": {
      "AlternativeNames": ["host.example.invalid", null, "host.example.invalid"],
      "ChallengePassword": null,
      "City": "Synthetic City",
      "CommonName": "host.example.invalid",
      "ContactPerson": "Synthetic Contact",
      "Country": "ZZ",
      "Email": "csr@example.invalid",
      "GivenName": "Synthetic",
      "Initials": "SC",
      "KeyBitLength": 4096,
      "KeyCurveId": "synthetic-curve",
      "KeyPairAlgorithm": "synthetic-algorithm",
      "KeyUsage": ["DigitalSignature", null, "FutureUsage"],
      "Organization": "Synthetic Org",
      "OrganizationalUnit": "Synthetic Unit",
      "State": "Synthetic State",
      "Surname": "Contact",
      "UnstructuredName": "synthetic-unstructured",
    },
    "SCEP": { "ChallengePassword": null },
  }
  let enrollment = @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment()
  assert_eq(enrollment.acme.challenge_type.value(), Some("Dns01"))
  assert_eq(enrollment.acme.eab_key_id.value(), Some("synthetic-key-id"))
  assert_eq(enrollment.acme.email.value(), Some("acme@example.invalid"))
  let csr = enrollment.csr_parameters
  assert_eq(
    csr.alternative_names.value(),
    Some(["host.example.invalid", "", "host.example.invalid"]),
  )
  assert_eq(csr.city.value(), Some("Synthetic City"))
  assert_eq(csr.common_name.value(), Some("host.example.invalid"))
  assert_eq(csr.contact_person.value(), Some("Synthetic Contact"))
  assert_eq(csr.country.value(), Some("ZZ"))
  assert_eq(csr.email.value(), Some("csr@example.invalid"))
  assert_eq(csr.given_name.value(), Some("Synthetic"))
  assert_eq(csr.initials.value(), Some("SC"))
  assert_eq(csr.key_bit_length.value(), Some(4096L))
  assert_eq(csr.key_curve_id.value(), Some("synthetic-curve"))
  assert_eq(csr.key_pair_algorithm.value(), Some("synthetic-algorithm"))
  assert_eq(
    csr.key_usage.value(),
    Some(["DigitalSignature", "", "FutureUsage"]),
  )
  assert_eq(csr.organization.value(), Some("Synthetic Org"))
  assert_eq(csr.organizational_unit.value(), Some("Synthetic Unit"))
  assert_eq(csr.state.value(), Some("Synthetic State"))
  assert_eq(csr.surname.value(), Some("Contact"))
  assert_eq(csr.unstructured_name.value(), Some("synthetic-unstructured"))
  assert_eq(enrollment.resource.json, raw)
}

///|
test "ACME and CSR defaults integer boundaries and malformed inputs" {
  for
    raw in (
      [
        {},
        { "ACME": null, "CSRParameters": null },
        {
          "ACME": { "ChallengeType": null, "EABKeyId": null, "Email": null },
          "CSRParameters": {
            "AlternativeNames": null,
            "KeyBitLength": null,
            "KeyUsage": null,
          },
        },
      ] : Array[Json]) {
    let enrollment = @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment()
    assert_eq(enrollment.acme.challenge_type.value(), Some(""))
    assert_eq(enrollment.acme.eab_key_id.value(), Some(""))
    assert_eq(enrollment.acme.email.value(), Some(""))
    assert_true(enrollment.csr_parameters.alternative_names is Null)
    assert_true(enrollment.csr_parameters.key_usage is Null)
    assert_true(enrollment.csr_parameters.key_bit_length is Null)
    assert_eq(enrollment.csr_parameters.common_name.value(), Some(""))
  }
  for
    (literal, expected) in [
      ("-9223372036854775808", -9223372036854775808L),
      ("-2048", -2048L),
      ("0", 0L),
      ("9223372036854775807", 9223372036854775807L),
    ] {
    let raw = @json.parse(
      "{\"CSRParameters\":{\"KeyBitLength\":" + literal + "}}",
      preserve_number_repr=true,
    )
    let enrollment = @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment()
    assert_eq(enrollment.csr_parameters.key_bit_length.value(), Some(expected))
  }
  for
    literal in [
      "-9223372036854775809", "9223372036854775808", "1.5", "1e3", "\"4096\"",
    ] {
    let raw = @json.parse(
      "{\"CSRParameters\":{\"KeyBitLength\":" + literal + "}}",
      preserve_number_repr=true,
    )
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  for
    raw in (
      [
        { "ACME": { "Email": 1 } },
        { "CSRParameters": { "AlternativeNames": "invalid" } },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Enrollment", raw).certificate_enrollment(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}
