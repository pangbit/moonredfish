///|
fn certificate_identifier_json(
  field : @moonredfish.Field[@moonredfish.CertificateIdentifier],
) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "null" }
    Value(item) =>
      {
        "state": "value",
        "value": {
          "City": parity_value(item.city),
          "CommonName": parity_value(item.common_name),
          "Country": parity_value(item.country),
          "DisplayString": parity_value(item.display_string),
          "Email": parity_value(item.email),
          "Organization": parity_value(item.organization),
          "OrganizationalUnit": parity_value(item.organizational_unit),
          "State": parity_value(item.state),
          "AdditionalCommonNames": account_strings(item.additional_common_names),
          "AdditionalOrganizationalUnits": account_strings(
            item.additional_organizational_units,
          ),
          "AlternativeNames": account_strings(item.alternative_names),
          "DomainComponents": account_strings(item.domain_components),
        },
      }
  }
}

///|
fn certificate_json(item : @moonredfish.Certificate) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "CertificateString": parity_value(item.certificate_string),
      "CertificateType": parity_value(item.certificate_type),
      "Fingerprint": parity_value(item.fingerprint),
      "FingerprintHashAlgorithm": parity_value(item.fingerprint_hash_algorithm),
      "SerialNumber": parity_value(item.serial_number),
      "SignatureAlgorithm": parity_value(item.signature_algorithm),
      "UefiSignatureOwner": parity_value(item.uefi_signature_owner),
      "ValidNotAfter": parity_value(item.valid_not_after),
      "ValidNotBefore": parity_value(item.valid_not_before),
      "CertificateUsageTypes": account_strings(item.certificate_usage_types),
      "KeyUsage": account_strings(item.key_usage),
      "Issuer": certificate_identifier_json(item.issuer),
      "Subject": certificate_identifier_json(item.subject),
      "Status": pcie_health(item.status),
    },
  }
}

///|
fn certificate_resource(
  field : @moonredfish.Field[@moonredfish.Resource],
) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(item) => { "state": "value", "value": task_entity_json(item) }
  }
}

///|
// Legacy projections keep their old item/error shape; the new navigation adapter
// observes the complete TypedCollection including per-URI failures.
fn certificate_collection_items(
  result : @moonredfish.TypedCollection[@moonredfish.Certificate],
) -> Json {
  match result.items {
    Null => { "state": "nil" }
    items => boot_items(items, certificate_json)
  }
}

///|
async fn certificate_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/CertificateTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid certificate manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("invalid certificate case")
    }
    out[id] = try {
      let owner = c.get(uri)
      let mut collection_failed = false
      let result = match kind {
        "certificate" => certificate_json(owner.certificate())
        "service" => certificate_resource(c.certificate_service(owner))
        "locations" => certificate_resource(c.certificate_locations(owner))
        "system_certificates" | "database_certificates" | "boot_certificates" => {
          let result = if kind == "boot_certificates" {
            c.boot_certificates(owner)
          } else {
            c.certificates(owner)
          }
          collection_failed = !result.failures.is_empty()
          certificate_collection_items(result)
        }
        "located" | "subjects" => {
          let result = if kind == "located" {
            c.certificate_location_certificates(owner)
          } else {
            c.certificate_subjects(owner)
          }
          collection_failed = !result.failures.is_empty()
          certificate_collection_items(result)
        }
        _ => fail("invalid certificate operation")
      }
      {
        "ok": !collection_failed,
        "error": @json.to_json(
          if collection_failed {
            "collection"
          } else {
            ""
          },
        ),
        "value": result,
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": @json.null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": @json.null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": @json.null }
      _ => fail("unexpected certificate fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
