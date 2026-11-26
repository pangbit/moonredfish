///|
async test "paged log entries keep distinct URIs with shared event identifiers" {
  let service = "/redfish/v1/Chassis/rack/LogServices/environment"
  let path = service + "/Entries"
  let next = path + "?$skip=2"
  let link = (uri : String) => ({ "@odata.id": Json::string(uri) } : Json)
  let client = @moonredfish.Client::from_inventory(
    Map([
      (service, { "Entries": link(path) }),
      (
        path,
        {
          "Members": [link(path + "/9"), link(path + "/2")],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(path + "/7"), link(path + "/5")] }),
      (path + "/9", { "Id": "9", "EventId": "ev-0007", "EventGroupId": 0 }),
      (path + "/2", { "Id": "2", "EventId": "ev-0031", "EventGroupId": 0 }),
      (path + "/7", { "Id": "7", "EventId": "ev-0007", "EventGroupId": 37 }),
      (path + "/5", { "Id": "5", "EventId": "ev-0007", "EventGroupId": 0 }),
    ]),
  )
  let result = client.get(service).log_service().entries(client)
  assert_true(result.failures.is_empty())
  guard result.items is Value(rows) else { fail("expected log entries") }
  assert_eq(rows.map(entry => entry.resource.uri), [
    path + "/9",
    path + "/2",
    path + "/7",
    path + "/5",
  ])
  assert_eq(rows.map(entry => entry.event_id().value()), [
    Some("ev-0007"),
    Some("ev-0031"),
    Some("ev-0007"),
    Some("ev-0007"),
  ])
  assert_eq(rows.map(entry => entry.event_group_id().value()), [
    Some(0L),
    Some(0L),
    Some(37L),
    Some(0L),
  ])
}

///|
test "event identifiers preserve missing, null and reported values independently" {
  let path = "/redfish/v1/Chassis/rack/LogServices/environment/Entries/10"
  let absent = @moonredfish.parse_resource(path, {
    "Id": "10",
    "MessageId": "Example.1.0.Observation",
  }).log_entry()
  assert_true(
    absent.event_id() is Missing && absent.event_group_id() is Missing,
  )
  let blank = @moonredfish.parse_resource(path, {
    "EventId": "",
    "EventGroupId": null,
  }).log_entry()
  assert_true(blank.event_id() is Value("") && blank.event_group_id() is Null)
  let zero = @moonredfish.parse_resource(path, {
    "EventId": null,
    "EventGroupId": 0,
  }).log_entry()
  assert_true(zero.event_id() is Null && zero.event_group_id() is Value(0L))
}
