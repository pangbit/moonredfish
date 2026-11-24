///|
fn signature_metadata_json(item : @moonredfish.Signature) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "SignatureString": parity_value(item.signature_string),
      "SignatureType": parity_value(item.signature_type),
      "SignatureTypeRegistry": parity_value(item.signature_type_registry),
      "UefiSignatureOwner": parity_value(item.uefi_signature_owner),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
async fn signature_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SignatureReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid signature manifest")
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
      fail("invalid signature case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_signatures(uri),
        signature_metadata_json,
      )
    } else {
      out[id] = {
        "ok": true,
        "error": "",
        "value": signature_metadata_json(c.get_signature(uri)),
      } catch {
        @moonredfish.InvalidResponse(_) =>
          { "ok": false, "error": "invalid_response", "value": null }
        @moonredfish.InvalidPath =>
          { "ok": false, "error": "invalid_path", "value": null }
        @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
          { "ok": false, "error": "http", "value": null }
        _ => fail("unexpected signature error")
      }
    }
  }
  { "cases": @json.to_json(out) }
}
