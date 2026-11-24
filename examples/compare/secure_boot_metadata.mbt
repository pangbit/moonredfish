///|
fn secure_boot_metadata_json(item : @moonredfish.SecureBoot) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "SecureBootCurrentBoot": parity_value(item.secure_boot_current_boot),
      "SecureBootMode": parity_value(item.secure_boot_mode),
      "SecureBootEnable": parity_value(item.secure_boot_enable),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
fn secure_boot_database_json(item : @moonredfish.SecureBootDatabase) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "DatabaseId": parity_value(item.database_id),
  }
}

///|
async fn secure_boot_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SecureBootReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid secure boot manifest")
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
      fail("invalid secure boot case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_secure_boots(uri),
        secure_boot_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "databases" {
        let boot = c.get_secure_boot(uri)
        typed_collection_json(
          boot.secure_boot_databases(c),
          secure_boot_database_json,
        )
      } else {
        {
          "ok": true,
          "error": "",
          "value": secure_boot_metadata_json(c.get_secure_boot(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected secure boot error")
    }
  }
  { "cases": @json.to_json(out) }
}
