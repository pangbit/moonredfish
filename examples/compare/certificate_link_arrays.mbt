///|
async fn certificate_link_array_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/CertificateLinkArrayTests").json
    is { "Cases": Array(cases), .. } else {
    fail("certificate link-array manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "Kind": String(kind), "URI": String(uri), .. } else {
      fail("certificate link-array case")
    }
    let owner = c.get(uri)
    let result = if kind == "located" {
      c.certificate_location_certificates(owner)
    } else {
      c.certificate_subjects(owner)
    }
    out[id] = typed_collection_json(result, navigation_certificate_json)
  }
  { "cases": @json.to_json(out) }
}
