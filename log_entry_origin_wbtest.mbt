///|
async test "reading log origins uses only the advertised log collection and entries" {
  let log = "/redfish/v1/Chassis/rack/LogServices/environment"
  let entries = log + "/Entries"
  let known = entries + "/known"
  let unavailable = entries + "/old"
  let unrelated = entries + "/other"
  let sensor = "/redfish/v1/Chassis/shared/Sensors/outlet"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        entries,
        { "Members": [link(known), link(unavailable), link(unrelated)] },
      ),
      (
        known,
        {
          "Severity": "Warning",
          "Links": { "OriginOfCondition": link(sensor) },
        },
      ),
      (
        unavailable,
        {
          "OriginOfConditionUnavailable": true,
          "Links": { "OriginOfCondition": link(sensor) },
        },
      ),
      (
        unrelated,
        {
          "OriginOfCondition": link(sensor),
          "Links": { "RelatedItem": [link(sensor)] },
        },
      ),
    ]),
  )
  let calls : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      calls.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let service = parse_resource(log, { "Entries": link(entries) }).log_service()
  let found = service.entries(client)
  guard found.items is Value([first, old, other]) else {
    fail("expected three log entries")
  }
  assert_true(found.failures.is_empty() && first.severity is Value("Warning"))
  let first_origin = first.origin_of_condition()
  assert_eq(first_origin.uri.value(), Some(sensor))
  assert_true(first_origin.unavailable is Missing)
  let old_origin = old.origin_of_condition()
  assert_eq(old_origin.uri.value(), Some(sensor))
  assert_true(old_origin.unavailable is Value(true))
  assert_true(other.origin_of_condition().uri is Missing)
  assert_eq(calls, [entries, known, unavailable, unrelated])
}

///|
test "log origin metadata preserves presence and a malformed link leaves the log readable" {
  let path = "/redfish/v1/Chassis/rack/LogServices/environment/Entries/1"
  let absent = parse_resource(path, {}).log_entry().origin_of_condition()
  assert_true(absent.uri is Missing && absent.unavailable is Missing)
  let nulls = parse_resource(path, {
      "Links": { "OriginOfCondition": null },
      "OriginOfConditionUnavailable": null,
    })
    .log_entry()
    .origin_of_condition()
  assert_true(nulls.uri is Null && nulls.unavailable is Null)
  let present = parse_resource(path, {
      "Links": null,
      "OriginOfConditionUnavailable": false,
    })
    .log_entry()
    .origin_of_condition()
  assert_true(present.uri is Null && present.unavailable is Value(false))
  let malformed = parse_resource(path, {
    "Message": "Recorded observation.",
    "Links": { "OriginOfCondition": {} },
  }).log_entry()
  assert_true(malformed.message is Value("Recorded observation."))
  try malformed.origin_of_condition() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected the missing link URI to be reported")
  }
}
