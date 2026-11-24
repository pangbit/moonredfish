///|
async fn resource_read_value(
  c : @moonredfish.Client,
  kind : String,
  uri : String,
) -> Json {
  match kind {
    "account" => account_manager_account_json(c.get_manager_account(uri))
    "role" => account_role_json(c.get_role(uri))
    "certificate" => certificate_json(c.get_certificate(uri))
    "spdm" =>
      { "SlotId": action_integer_json(c.get_certificate(uri).spdm.slot_id) }
    "spdm_decimal" =>
      { "SlotId": policy_signed_json(c.get_certificate(uri).spdm.slot_id) }
    _ => {
      let owner = c.get(uri)
      match kind {
        "service" => certificate_resource(c.certificate_service(owner))
        "locations" => certificate_resource(c.certificate_locations(owner))
        _ => fail("unexpected read fixture operation")
      }
    }
  }
}

///|
async fn resource_read_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/ResourceReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("read manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "Kind": String(kind), "URI": String(uri), .. } else {
      fail("read case")
    }
    out[id] = try {
      if [
          "system_certificates", "database_certificates", "boot_certificates", "located",
          "subjects",
        ].contains(kind) {
        let owner = c.get(uri)
        let result = if kind == "boot_certificates" {
          c.boot_certificates(owner)
        } else if kind == "located" {
          c.certificate_location_certificates(owner)
        } else if kind == "subjects" {
          c.certificate_subjects(owner)
        } else {
          c.certificates(owner)
        }
        {
          "ok": result.failures.is_empty(),
          "error": @json.to_json(
            if result.failures.is_empty() {
              ""
            } else {
              "collection"
            },
          ),
          "value": certificate_collection_items(result),
        }
      } else {
        { "ok": true, "error": "", "value": resource_read_value(c, kind, uri) }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": @json.null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": @json.null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": @json.null }
      _ => fail("unexpected read fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
