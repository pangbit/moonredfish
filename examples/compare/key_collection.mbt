///|
fn key_collection_error(error : Error) -> String {
  match error {
    @moonredfish.InvalidResponse(_) => "invalid_response"
    @moonredfish.InvalidPath => "invalid_path"
    @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) => "http"
    @moonredfish.PaginationCycle => "pagination_cycle"
    _ => "other"
  }
}

///|
async fn key_collection_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/KeyCollectionTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid key collection manifest")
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
      fail("invalid key collection case")
    }
    let result = if operation == "account" {
      let account = c.get(uri).manager_account()
      c.account_keys(account.resource)
    } else {
      c.list_referenced_keys(uri)
    }
    let errors : Map[String, Json] = Map([])
    for uri, error in result.failures {
      errors[uri] = @json.to_json(key_collection_error(error))
    }
    out[id] = {
      "ok": result.failures.is_empty(),
      "error": @json.to_json(
        if result.failures.is_empty() {
          ""
        } else {
          "collection"
        },
      ),
      "value": {
        "items": match result.items {
          Null => { "state": "nil" }
          Value(keys) =>
            { "state": "value", "value": @json.to_json(keys.map(key_json)) }
          Missing => (fail("unexpected missing Key collection") : Json)
        },
        "failures": @json.to_json(errors),
      },
    }
  }
  { "cases": @json.to_json(out) }
}
