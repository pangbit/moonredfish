///|
fn event_log_inventory_fixture(
  kind : String,
  id : String,
) -> Client raise RedfishError {
  let owners = "/redfish/v1/" + kind
  let owner = owners + "/" + id
  let services = owner + "/LogServices"
  let service = services + "/environment"
  let entries = service + "/Entries"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  Client::from_inventory(
    Map([
      (DefaultServiceRoot, Json::object(Map([(kind, link(owners))]))),
      (owners, { "Members": [link(owner)] }),
      (owner, { "Id": @json.to_json(id), "LogServices": link(services) }),
      (
        services,
        { "Members": [link(services + "/unavailable"), link(service)] },
      ),
      (service, { "Id": "environment", "Entries": link(entries) }),
      (
        entries,
        {
          "Members": [link(entries + "/9"), link(entries + "/unavailable")],
          "Members@odata.nextLink": @json.to_json(entries + "?$skip=2"),
        },
      ),
      (entries + "?$skip=2", { "Members": [link(entries + "/2")] }),
      (
        entries + "/9",
        {
          "Id": "9",
          "EntryType": "Event",
          "Created": "2026-01-06T09:00:00Z",
          "EventTimestamp": "2026-01-06T09:57:12.345+01:00",
          "Resolution": "  Check the inlet reading.\nRecord the result.  ",
          "Severity": "Warning",
          "Message": "Inlet temperature above range.",
        },
      ),
      (
        entries + "/2",
        {
          "Id": "2",
          "EntryType": "Event",
          "Created": "2026-01-06T09:05:00Z",
          "Resolved": true,
          "Severity": "OK",
          "Message": "Inlet temperature returned to range.",
        },
      ),
    ]),
  )
}

///|
async test "strict log readers stop when an advertised service or entry returns 404" {
  let client = event_log_inventory_fixture("Chassis", "rack")
  let root = client.service_root()
  guard client.list_chassis(root).items is Value([rack]) else {
    fail("expected rack")
  }
  try client.log_services(rack.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict log service failure")
  }
  let service = client.get("/redfish/v1/Chassis/rack/LogServices/environment")
  try client.log_entries(service) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict entry failure")
  }
}

///|
async test "readable log entries preserve collection order and distinguish service and entry failures" {
  let client = event_log_inventory_fixture("Chassis", "rack")
  let root = client.service_root()
  guard client.list_chassis(root).items is Value([rack]) else {
    fail("expected rack")
  }
  let services = client.list_log_services(rack.resource)
  let logs = "/redfish/v1/Chassis/rack/LogServices"
  assert_eq(services.failures.length(), 1)
  assert_true(
    services.failures.get(logs + "/unavailable") is Some(HttpStatus(404)),
  )
  guard services.items is Value([environment]) else {
    fail("expected a readable log service")
  }
  assert_eq(environment.resource.id, Some("environment"))
  let path = environment.resource.uri + "/Entries"
  let result = environment.entries(client)
  assert_eq(result.failures.length(), 1)
  assert_true(
    result.failures.get(path + "/unavailable") is Some(HttpStatus(404)),
  )
  guard result.items is Value(entries) else {
    fail("expected readable entries")
  }
  assert_eq(entries.map(e => e.resource.id), [Some("9"), Some("2")])
  assert_eq(entries.map(e => e.created.value()), [
    Some("2026-01-06T09:00:00Z"),
    Some("2026-01-06T09:05:00Z"),
  ])
  assert_true(
    entries[0].event_timestamp() is Value("2026-01-06T09:57:12.345+01:00"),
  )
  assert_true(
    entries[0].resolution()
    is Value("  Check the inlet reading.\nRecord the result.  "),
  )
  assert_true(
    entries[1].event_timestamp() is Missing &&
    entries[1].resolution() is Missing,
  )
  assert_eq(entries.map(e => e.severity.value()), [Some("Warning"), Some("OK")])
  assert_eq(entries.map(e => e.message.value()), [
    Some("Inlet temperature above range."),
    Some("Inlet temperature returned to range."),
  ])
  let limited = { ..client, max_pages: 1, }
  let one_page = environment.entries(limited)
  guard one_page.items is Value([first]) else {
    fail("expected one readable entry from page one")
  }
  assert_eq(first.resource.id, Some("9"))
  assert_true(one_page.failures.get(path) is Some(PageLimit))
}

///|
test "log event time and resolution retain null and empty strings independently" {
  let path = "/redfish/v1/Chassis/rack/LogServices/environment/Entries/1"
  let blank_time = parse_resource(path, {
    "EventTimestamp": "",
    "Resolution": null,
  }).log_entry()
  assert_true(blank_time.event_timestamp() is Value(""))
  assert_true(blank_time.resolution() is Null)
  let blank_advice = parse_resource(path, {
    "EventTimestamp": null,
    "Resolution": "",
  }).log_entry()
  assert_true(blank_advice.event_timestamp() is Null)
  assert_true(blank_advice.resolution() is Value(""))
}

///|
async test "unadvertised log collections make no requests and empty advertised collections are fetched" {
  let log_path = "/redfish/v1/Systems/node/LogServices"
  let entry_path = log_path + "/events/Entries"
  let calls = []
  let client = drive_volume_fixture(
    Map([
      (log_path, (200, "{\"Members\":[]}")),
      (entry_path, (200, "{\"Members\":[]}")),
    ]),
    calls,
  )
  let bodies : Array[Json] = [{}, { "LogServices": null, "Entries": null }]
  for body in bodies {
    let owner = parse_resource("/redfish/v1/Systems/node", body)
    let logs = client.list_log_services(owner)
    let entries = parse_resource(log_path + "/events", body)
      .log_service()
      .entries(client)
    assert_true(logs.items is Null && logs.failures.is_empty())
    assert_true(entries.items is Null && entries.failures.is_empty())
  }
  assert_true(calls.is_empty())
  let owner = parse_resource("/redfish/v1/Systems/node", {
    "LogServices": { "@odata.id": @json.to_json(log_path) },
  })
  let logs = client.list_log_services(owner)
  assert_true(logs.items is Null && logs.failures.is_empty())
  let service = parse_resource(log_path + "/events", {
    "Entries": { "@odata.id": @json.to_json(entry_path) },
  }).log_service()
  let entries = service.entries(client)
  assert_true(entries.items is Null && entries.failures.is_empty())
  assert_eq(calls, [log_path, entry_path])
}

///|
async test "system event history follows the system's advertised log service" {
  let client = event_log_inventory_fixture("Systems", "node")
  let root = client.service_root()
  guard client.list_systems(root).items is Value([system]) else {
    fail("expected system")
  }
  let logs = client.list_log_services(system.resource)
  guard logs.items is Value([service]) else {
    fail("expected system log service")
  }
  let path = "/redfish/v1/Systems/node/LogServices"
  assert_eq(service.resource.uri, path + "/environment")
  assert_true(logs.failures.get(path + "/unavailable") is Some(HttpStatus(404)))
  let result = service.entries(client)
  guard result.items is Value(items) else { fail("expected system events") }
  assert_eq(items.map(entry => entry.resource.id), [Some("9"), Some("2")])
  assert_true(
    result.failures.get(path + "/environment/Entries/unavailable")
    is Some(HttpStatus(404)),
  )
}
