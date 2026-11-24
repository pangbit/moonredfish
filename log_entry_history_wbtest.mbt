///|
async test "related log links reuse the entries read across pages" {
  let service_uri = "/redfish/v1/Chassis/rack/LogServices/environment"
  let path = service_uri + "/Entries"
  let original = path + "/9"
  let followup = path + "/2"
  let unavailable = path + "/unavailable"
  let outside = path + "/archived"
  let next = path + "?$skip=2"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  let snapshot = Client::from_inventory(
    Map([
      (
        path,
        {
          "Members": [link(followup), link(unavailable)],
          "Members@odata.nextLink": @json.to_json(next),
        },
      ),
      (next, { "Members": [link(original)] }),
      (
        followup,
        {
          "Severity": "OK",
          "Links": {
            "RelatedLogEntries": [
              link(original),
              link(unavailable),
              link(outside),
            ],
          },
        },
      ),
      (original, { "Severity": "Warning", "Resolved": true }),
    ]),
  )
  let calls = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      calls.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let result = parse_resource(service_uri, { "Entries": link(path) })
    .log_service()
    .entries(client)
  guard result.items is Value([later, first]) else {
    fail("expected both readable entries")
  }
  assert_eq([later.resource.uri, first.resource.uri], [followup, original])
  assert_eq(
    later.related_log_entry_links().value(),
    Some([original, unavailable, outside]),
  )
  assert_true(first.resolved() is Value(true) && later.resolved() is Missing)
  assert_true(first.related_log_entry_links() is Missing)
  assert_true(result.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(calls, [path, next, followup, unavailable, original])
}

///|
test "related entries and resolution preserve independent field presence and validation" {
  let path = "/redfish/v1/Systems/node/LogServices/history/Entries/1"
  let empty = parse_resource(path, {
    "Resolved": false,
    "Links": { "RelatedLogEntries": [] },
  }).log_entry()
  assert_true(
    empty.resolved() is Value(false) &&
    empty.related_log_entry_links() is Value([]),
  )
  let nulls = parse_resource(path, {
    "Resolved": null,
    "Links": { "RelatedLogEntries": null },
  }).log_entry()
  assert_true(
    nulls.resolved() is Null && nulls.related_log_entry_links() is Null,
  )
  let wrong = parse_resource(path, {
    "Message": "Routine observation.",
    "Resolved": true,
    "Links": { "RelatedLogEntries": [{}] },
  }).log_entry()
  assert_true(
    wrong.resolved() is Value(true) &&
    wrong.message is Value("Routine observation."),
  )
  try wrong.related_log_entry_links() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an invalid related entry link")
  }
  let invalid_flag = parse_resource(path, {
    "Resolved": "false",
    "Links": { "RelatedItem": [{ "@odata.id": @json.to_json(path) }] },
    "RelatedLogEntries": [{ "@odata.id": @json.to_json(path) }],
  }).log_entry()
  assert_true(invalid_flag.related_log_entry_links() is Missing)
  try invalid_flag.resolved() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an invalid resolution flag")
  }
}
