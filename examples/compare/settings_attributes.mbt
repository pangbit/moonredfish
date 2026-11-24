///|
fn settings_attribute_success(value : Json) -> Json {
  { "ok": true, "error": "", "value": value }
}

///|
async fn settings_attributes_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SettingsAttributeTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid settings attribute manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is {
        "ID": String(id),
        "URI": String(uri),
        "Operation": String(operation),
        "Name": String(name),
        ..
      } else {
      fail("invalid settings attribute case")
    }
    let attributes = @moonredfish.SettingsAttributes::from_json(c.get(uri).json)
    out[id] = try {
      match operation {
        "string" =>
          settings_attribute_success(@json.to_json(attributes.string(name)))
        "float64" =>
          settings_attribute_success(@json.to_json(attributes.float64(name)))
        "int" =>
          settings_attribute_success(
            @json.to_json(attributes.int(name).to_string()),
          )
        "bool" =>
          settings_attribute_success(@json.to_json(attributes.bool(name)))
        _ => fail("unexpected settings attribute operation")
      }
    } catch {
      @moonredfish.ExpectedNumber(_) =>
        { "ok": false, "error": "type", "value": null }
      _ => fail("unexpected settings attribute error")
    }
  }
  { "cases": @json.to_json(out) }
}
