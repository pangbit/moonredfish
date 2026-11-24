///|
fn boot_option_metadata_json(item : @moonredfish.BootOption) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "Alias": parity_value(item.boot_alias),
      "BootOptionReference": parity_value(item.boot_option_reference),
      "DisplayName": parity_value(item.display_name),
      "UefiDevicePath": parity_value(item.uefi_device_path),
      "BootOptionEnabled": parity_value(item.boot_option_enabled),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
      "RelatedItemCount": policy_signed_json(item.related_item_count),
    },
  }
}

///|
async fn boot_option_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/BootOptionReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid boot option manifest")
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
      fail("invalid boot option case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_boot_options(uri),
        boot_option_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "related" {
        let option = c.get_boot_option(uri)
        typed_collection_json(option.related_item(c), task_entity_json)
      } else {
        {
          "ok": true,
          "error": "",
          "value": boot_option_metadata_json(c.get_boot_option(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected boot option error")
    }
  }
  { "cases": @json.to_json(out) }
}
