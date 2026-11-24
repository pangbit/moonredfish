///|
fn secure_boot_database_metadata_json(
  item : @moonredfish.SecureBootDatabase,
) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "DatabaseId": parity_value(item.database_id),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
fn secure_boot_signature_json(item : @moonredfish.Signature) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "SignatureString": parity_value(item.signature_string),
    "SignatureType": parity_value(item.signature_type),
    "SignatureTypeRegistry": parity_value(item.signature_type_registry),
    "UefiSignatureOwner": parity_value(item.uefi_signature_owner),
  }
}

///|
async fn secure_boot_database_metadata_inventory(
  c : @moonredfish.Client,
) -> Json {
  guard c.get("/redfish/v1/SecureBootDatabaseReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid secure boot database manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is {
        "ID": String(id),
        "URI": String(uri),
        "Operation": String(operation),
        ..
      } else {
      fail("invalid secure boot database case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_secure_boot_databases(uri),
        secure_boot_database_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "signatures" {
        let database = c.get_secure_boot_database(uri)
        typed_collection_json(
          database.signatures(c),
          secure_boot_signature_json,
        )
      } else if operation == "certificates" {
        let database = c.get_secure_boot_database(uri)
        typed_collection_json(database.certificates(c), linked_certificate_json)
      } else {
        {
          "ok": true,
          "error": "",
          "value": secure_boot_database_metadata_json(
            c.get_secure_boot_database(uri),
          ),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected secure boot database error")
    }
  }
  { "cases": @json.to_json(out) }
}
