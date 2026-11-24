///|
fn navigation_certificate_json(item : @moonredfish.Certificate) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "CertificateString": parity_value(item.certificate_string),
    "Fingerprint": parity_value(item.fingerprint),
    "CertificateUsageTypes": account_strings(item.certificate_usage_types),
    "SPDM.SlotId": action_integer_json(item.spdm.slot_id),
  }
}

///|
async fn certificate_navigation_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/CertificateNavigationTests").json
    is { "Cases": Array(cases), .. } else {
    fail("certificate navigation manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "Kind": String(kind), "URI": String(uri), .. } else {
      fail("certificate navigation case")
    }
    let owner = c.get(uri)
    let result = if kind == "boot" {
      c.boot_certificates(owner)
    } else {
      c.certificates(owner)
    }
    out[id] = typed_collection_json(result, navigation_certificate_json)
  }
  { "cases": @json.to_json(out) }
}
