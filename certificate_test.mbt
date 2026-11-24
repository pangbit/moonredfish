///|
test "certificate identifiers retain reported order text and raw metadata" {
  let identity : Json = {
    "CommonName": "leaf.example.invalid",
    "AdditionalCommonNames": ["second", "first", "second"],
    "AlternativeNames": ["alt.example.invalid"],
    "DomainComponents": ["example", "invalid"],
    "Oem": { "Synthetic": true },
  }
  let raw : Json = {
    "CertificateString": "synthetic-not-a-real-certificate",
    "CertificateType": "FutureFormat",
    "Fingerprint": "aA:00:bB",
    "SerialNumber": "00Af",
    "KeyUsage": ["FutureUsage", "FutureUsage"],
    "Subject": identity,
    "Issuer": { "CommonName": "issuer.example.invalid" },
    "ValidNotBefore": "future-date-format",
    "SPDM": { "SlotId": 3 },
  }
  let cert = @moonredfish.parse_resource("/redfish/v1/Certificates/demo", raw).certificate()
  assert_eq(cert.resource.json, raw)
  assert_eq(
    cert.certificate_string.value(),
    Some("synthetic-not-a-real-certificate"),
  )
  assert_eq(cert.certificate_type.value(), Some("FutureFormat"))
  assert_eq(cert.fingerprint.value(), Some("aA:00:bB"))
  assert_eq(cert.serial_number.value(), Some("00Af"))
  assert_eq(cert.key_usage.value(), Some(["FutureUsage", "FutureUsage"]))
  assert_eq(cert.subject.value().unwrap().json, identity)
  assert_eq(
    cert.subject.value().unwrap().additional_common_names.value(),
    Some(["second", "first", "second"]),
  )
  assert_eq(
    cert.issuer.value().unwrap().common_name.value(),
    Some("issuer.example.invalid"),
  )
  assert_eq(cert.valid_not_before.value(), Some("future-date-format"))
}

///|
test "certificate defaults follow Go structs while retaining empty lists" {
  let cert = @moonredfish.parse_resource("/redfish/v1/Certificates/demo", {
    "CertificateString": "",
    "Issuer": null,
    "Subject": { "CommonName": null, "AlternativeNames": [] },
    "KeyUsage": [],
    "Status": { "Health": null },
  }).certificate()
  assert_eq(cert.certificate_string.value(), Some(""))
  assert_eq(cert.certificate_type.value(), Some(""))
  assert_eq(cert.issuer.value().unwrap().common_name.value(), Some(""))
  assert_eq(cert.subject.value().unwrap().common_name.value(), Some(""))
  assert_eq(cert.subject.value().unwrap().country.value(), Some(""))
  assert_eq(cert.subject.value().unwrap().alternative_names.value(), Some([]))
  assert_eq(cert.key_usage.value(), Some([]))
  assert_eq(cert.status.value().unwrap().health.value(), Some(""))
  assert_true(cert.spdm.slot_id is Null)
}

///|
test "certificate readers reject wrong field and SPDM types" {
  for
    raw in (
      [
        { "Issuer": [] },
        { "Subject": { "AlternativeNames": [false] } },
        { "SPDM": "not-an-object" },
        { "SPDM": { "SlotId": 1.5 } },
        { "CertificateUsageTypes": "Web" },
        { "CertificateString": false },
        { "ValidNotAfter": 123 },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Certificates/demo", raw).certificate(),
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
test "certificate nil slices and null string members use Go defaults" {
  let raw : Json = {
    "CertificateUsageTypes": [null, "FutureUsage", null],
    "KeyUsage": null,
    "Subject": { "AlternativeNames": [null, "second", "second"] },
    "SPDM": { "SlotId": 7 },
  }
  let cert = @moonredfish.parse_resource("/redfish/v1/Certificates/demo", raw).certificate()
  assert_eq(cert.resource.json, raw)
  assert_eq(cert.certificate_usage_types.value(), Some(["", "FutureUsage", ""]))
  assert_true(cert.key_usage is Null)
  assert_eq(
    cert.subject.value().unwrap().alternative_names.value(),
    Some(["", "second", "second"]),
  )
  assert_true(cert.issuer.value().unwrap().domain_components is Null)
  assert_eq(cert.spdm.slot_id.value(), Some(7L))
}

///|
fn certificate_rejected(raw : Json) -> Bool {
  try {
    ignore(
      @moonredfish.parse_resource("/redfish/v1/Certificates/demo", raw).certificate(),
    )
    false
  } catch {
    @moonredfish.InvalidResponse(_) => true
    _ => false
  }
}

///|
test "certificate rejects every selected scalar and list wrong type" {
  for
    key in [
      "CertificateString", "CertificateType", "Fingerprint", "FingerprintHashAlgorithm",
      "SerialNumber", "SignatureAlgorithm", "UefiSignatureOwner", "ValidNotAfter",
      "ValidNotBefore",
    ] {
    let raw : Map[String, Json] = Map([])
    raw[key] = false
    assert_true(certificate_rejected(@json.to_json(raw)), msg=key)
  }
  for key in ["CertificateUsageTypes", "KeyUsage"] {
    let raw : Map[String, Json] = Map([])
    raw[key] = [false]
    assert_true(certificate_rejected(@json.to_json(raw)), msg=key)
  }
  for key in ["State", "Health", "HealthRollup"] {
    let status : Map[String, Json] = Map([])
    status[key] = 1
    assert_true(
      certificate_rejected({ "Status": @json.to_json(status) }),
      msg="Status." + key,
    )
  }
}

///|
test "certificate nested identifiers reject every selected wrong field type" {
  for parent in ["Issuer", "Subject"] {
    for
      key in [
        "City", "CommonName", "Country", "DisplayString", "Email", "Organization",
        "OrganizationalUnit", "State",
      ] {
      let identifier : Map[String, Json] = Map([])
      identifier[key] = false
      let raw : Map[String, Json] = Map([])
      raw[parent] = @json.to_json(identifier)
      assert_true(
        certificate_rejected(@json.to_json(raw)),
        msg=parent + "." + key,
      )
    }
    for
      key in [
        "AdditionalCommonNames", "AdditionalOrganizationalUnits", "AlternativeNames",
        "DomainComponents",
      ] {
      let identifier : Map[String, Json] = Map([])
      identifier[key] = [false]
      let raw : Map[String, Json] = Map([])
      raw[parent] = @json.to_json(identifier)
      assert_true(
        certificate_rejected(@json.to_json(raw)),
        msg=parent + "." + key,
      )
    }
  }
}

///|
test "certificate SPDM preserves signed 64 bit boundaries and lexical rules" {
  for text in ["-9223372036854775808", "0", "9223372036854775807"] {
    let raw = @json.parse(
      "{\"SPDM\":{\"SlotId\":" + text + "}}",
      preserve_number_repr=true,
    )
    let cert = @moonredfish.parse_resource("/redfish/v1/Certificates/demo", raw).certificate()
    assert_eq(cert.spdm.slot_id.value().unwrap().to_string(), text)
    guard raw is { "SPDM": spdm, .. } else { fail("SPDM fixture") }
    assert_eq(cert.spdm.json, spdm)
  }
  for
    text in ["-9223372036854775809", "9223372036854775808", "1.0", "1e2", "1.5"] {
    let raw = @json.parse(
      "{\"SPDM\":{\"SlotId\":" + text + "}}",
      preserve_number_repr=true,
    )
    assert_true(certificate_rejected(raw), msg=text)
  }
}
