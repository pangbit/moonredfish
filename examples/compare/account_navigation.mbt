///|
/// Actual owner-navigation calls, retaining items and every failure URI.
async fn account_navigation_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountNavigationTests").json
    is { "Cases": Array(cases), .. } else {
    fail("account navigation manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("account navigation case")
    }
    let service = c.get(uri)
    out[id] = match kind {
      "account" =>
        typed_collection_json(c.accounts(service), account_manager_account_json)
      "role" => typed_collection_json(c.roles(service), account_role_json)
      _ => fail("unexpected navigation family")
    }
  }
  { "cases": @json.to_json(out) }
}
