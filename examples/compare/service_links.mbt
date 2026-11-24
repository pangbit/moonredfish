///|
async fn service_link_observation(
  client : @moonredfish.Client,
  owner : @moonredfish.Resource,
  kind : String,
) -> Json {
  try {
    let value = match kind {
      "account" => client.account_service(owner)
      "certificate" => client.certificate_service(owner)
      "locations" => client.certificate_locations(owner)
      _ => fail("unexpected singleton family")
    }
    { "ok": true, "error": "", "value": certificate_resource(value) }
  } catch {
    @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
      { "ok": false, "error": "http", "value": null }
    @moonredfish.InvalidResponse(_) =>
      { "ok": false, "error": "invalid_response", "value": null }
    @moonredfish.InvalidPath =>
      { "ok": false, "error": "invalid_path", "value": null }
    _ => fail("unexpected singleton error")
  }
}

///|
async fn service_link_inventory(client : @moonredfish.Client) -> Json {
  guard client.get("/redfish/v1/ServiceLinkTests").json
    is { "Cases": Array(cases), .. } else {
    fail("singleton manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "Kind": String(kind), "URI": String(uri), .. } else {
      fail("singleton case")
    }
    let owner = client.get(uri)
    let calls = []
    for _ in 0..<2 {
      calls.push(service_link_observation(client, owner, kind))
    }
    out[id] = { "calls": @json.to_json(calls) }
  }
  { "cases": @json.to_json(out) }
}
