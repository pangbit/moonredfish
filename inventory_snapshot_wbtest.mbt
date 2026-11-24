///|
async test "inventory reads keep the original response after the input map changes" {
  let uri = "/redfish/v1/Systems/node"
  let fields : Map[String, Json] = { "Id": "original" }
  let resources : Map[String, Json] = Map([(uri, Json::object(fields))])
  let client = Client::from_inventory(resources)
  fields["Id"] = "edited"
  resources[uri] = { "Id": "replacement" }
  assert_eq(client.get(uri).id, Some("original"))
  let response = client.get_response(uri)
  guard response.response is Some(raw) else { fail("expected snapshot body") }
  assert_eq(raw.status, 200)
  assert_eq(raw.body, b"{\"Id\":\"original\"}")
  let missing = client.get_response(uri + "/unavailable")
  assert_true(missing.error is Some(HttpStatus(404)))
}

///|
async test "inventory reads apply response and traversal byte limits" {
  let client = Client::from_inventory({
    "/redfish/v1/": { "Systems": { "@odata.id": "/redfish/v1/Systems" } },
    "/redfish/v1/Systems": { "Members": [] },
  })
  let root_size = client.service_root().raw_data().length()
  let small = { ..client, max_response_bytes: root_size - 1, }
  try small.service_root() catch {
    ResponseTooLarge => ()
    error => raise error
  } noraise {
    _ => fail("expected a per-response limit")
  }
  let limited = { ..client, max_total_response_bytes: root_size, }
  try limited.systems() catch {
    TotalResponseTooLarge => ()
    error => raise error
  } noraise {
    _ => fail("expected the service root to consume the traversal budget")
  }
}
