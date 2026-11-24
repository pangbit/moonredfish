///|
fn virtual_media_metadata_json(item : @moonredfish.VirtualMedia) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "ConnectedVia": parity_value(item.connected_via),
      "EjectPolicy": parity_value(item.eject_policy),
      "EjectTimeout": parity_value(item.eject_timeout),
      "Image": parity_value(item.image),
      "ImageName": parity_value(item.image_name),
      "MediaType": parity_value(item.media_type),
      "TransferMethod": parity_value(item.transfer_method),
      "TransferProtocolType": parity_value(item.transfer_protocol_type),
      "UserName": parity_value(item.user_name),
      "Inserted": media_pointer_bool(item.inserted),
      "VerifyCertificate": parity_value(item.verify_certificate),
      "WriteProtected": media_pointer_bool(item.write_protected),
      "MediaTypes": account_strings(item.media_types),
      "Status": pcie_health(item.status),
      "SupportsMediaEject": @json.to_json(item.supports_media_eject),
      "SupportsMediaInsert": @json.to_json(item.supports_media_insert),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
async fn virtual_media_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/VirtualMediaReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid virtual media manifest")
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
      fail("invalid virtual media case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_virtual_media(uri),
        virtual_media_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "server_certificates" ||
        operation == "client_certificates" {
        let media = c.get_virtual_media(uri)
        if operation == "server_certificates" {
          typed_collection_json(media.certificates(c), linked_certificate_json)
        } else {
          typed_collection_json(
            media.client_certificates(c),
            linked_certificate_json,
          )
        }
      } else {
        {
          "ok": true,
          "error": "",
          "value": virtual_media_metadata_json(c.get_virtual_media(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected virtual media error")
    }
  }
  { "cases": @json.to_json(out) }
}
