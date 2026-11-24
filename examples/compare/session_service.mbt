///|
fn session_service_json(item : @moonredfish.SessionService) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "AbsoluteSessionTimeout": policy_unsigned_json(
      item.absolute_session_timeout,
    ),
    "AbsoluteSessionTimeoutEnabled": parity_value(
      item.absolute_session_timeout_enabled,
    ),
    "ODataContext": parity_value(item.odata_context),
    "ODataType": parity_value(item.odata_type),
    "Oem": key_oem(item.oem),
    "ServiceEnabled": parity_value(item.service_enabled),
    "SessionTimeout": policy_unsigned_json(item.session_timeout),
    "Status": pcie_health(item.status),
  }
}

///|
fn session_service_session_json(item : @moonredfish.Session) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "UserName": parity_value(item.user_name),
    "SessionType": parity_value(item.session_type),
    "Roles": account_strings(item.roles),
  }
}

///|
async fn session_service_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SessionServiceTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid session service manifest")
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
      fail("invalid session service case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_session_services(uri),
        session_service_json,
      )
      continue
    }
    out[id] = try {
      if operation == "sessions" {
        let service = c.get_session_service(uri)
        typed_collection_json(service.sessions(c), session_service_session_json)
      } else {
        {
          "ok": true,
          "error": "",
          "value": session_service_json(c.get_session_service(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected session service error")
    }
  }
  { "cases": @json.to_json(out) }
}
