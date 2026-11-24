///|
fn media_pointer_bool(value : @moonredfish.Field[Bool]) -> Json {
  match value {
    Missing | Null => { "state": "nil" }
    Value(value) => { "state": "value", "value": @json.to_json(value) }
  }
}

///|
fn virtual_media_json(item : @moonredfish.VirtualMedia) -> Json {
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
    },
  }
}

///|
async fn virtual_media_inventory(
  c : @moonredfish.Client,
  manifest~ : String = "/redfish/v1/VirtualMediaTests",
) -> Json {
  guard c.get(manifest).json is { "Cases": Array(cases), .. } else {
    fail("invalid virtual media manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("invalid virtual media case")
    }
    out[id] = try {
      let mut collection_failed = false
      let result = if kind == "media" {
        virtual_media_json(c.get_virtual_media(uri))
      } else {
        let owner = c.get(uri)
        match kind {
          "system_media" | "manager_media" => {
            let media = c.virtual_media(owner)
            collection_failed = !media.failures.is_empty()
            match media.items {
              Null => { "state": "nil" }
              items => boot_items(items, virtual_media_json)
            }
          }
          "server_certificates" => {
            let certificates = c.certificates(owner)
            collection_failed = !certificates.failures.is_empty()
            certificate_collection_items(certificates)
          }
          "client_certificates" => {
            let certificates = c.virtual_media_client_certificates(owner)
            collection_failed = !certificates.failures.is_empty()
            certificate_collection_items(certificates)
          }
          _ => fail("invalid virtual media operation")
        }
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
      _ => fail("unexpected virtual media fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
