///|
fn key_service_json(item : @moonredfish.KeyService) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "ODataContext": parity_value(item.odata_context),
    "ODataType": parity_value(item.odata_type),
    "Oem": key_oem(item.oem),
  }
}

///|
fn key_service_policy_json(item : @moonredfish.KeyPolicy) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "IsDefault": parity_value(item.is_default),
    "KeyPolicyType": parity_value(item.key_policy_type),
  }
}

///|
fn key_service_secret_json(item : @moonredfish.Key) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "KeyType": parity_value(item.key_type),
  }
}

///|
async fn key_service_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/KeyServiceTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid key service manifest")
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
      fail("invalid key service case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_key_services(uri),
        key_service_json,
      )
      continue
    }
    out[id] = try {
      if operation == "policies" || operation == "secrets" {
        let service = c.get_key_service(uri)
        if operation == "policies" {
          typed_collection_json(
            service.nvmeof_key_policies(c),
            key_service_policy_json,
          )
        } else {
          typed_collection_json(
            service.nvmeof_secrets(c),
            key_service_secret_json,
          )
        }
      } else {
        {
          "ok": true,
          "error": "",
          "value": key_service_json(c.get_key_service(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected key service error")
    }
  }
  { "cases": @json.to_json(out) }
}
