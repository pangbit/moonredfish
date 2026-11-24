///|
async fn virtual_media_navigation_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/VirtualMediaNavigationTests").json
    is { "Cases": Array(cases), .. } else {
    fail("media navigation manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "Kind": String(kind), "URI": String(uri), .. } else {
      fail("media navigation case")
    }
    if kind == "direct" {
      out[id] = typed_collection_json(
        c.list_referenced_virtual_media(uri),
        virtual_media_json,
      )
    } else {
      let owner = c.get(uri)
      out[id] = match kind {
        "system" | "manager" =>
          typed_collection_json(c.virtual_media(owner), virtual_media_json)
        "client" =>
          typed_collection_json(
            c.virtual_media_client_certificates(owner),
            navigation_certificate_json,
          )
        "server" =>
          typed_collection_json(
            c.certificates(owner),
            navigation_certificate_json,
          )
        _ => fail("media navigation kind")
      }
    }
  }
  { "cases": @json.to_json(out) }
}
