///|
test "task service metadata enums and existing fields are retained" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#TaskService.TaskService",
    "@odata.type": "#TaskService.v1_3_0.TaskService",
    "Oem": { "Synthetic": true },
    "CompletedTaskOverWritePolicy": "Oldest",
    "DateTime": "2026-01-01T00:00:00Z",
    "LifeCycleEventOnTaskStateChange": true,
    "ServiceEnabled": true,
    "TaskAutoDeleteTimeoutMinutes": 60,
    "TaskMonitorAutoExpirySeconds": 300,
    "Status": { "State": "Enabled", "Health": "OK" },
  }
  let service = @moonredfish.parse_resource("/redfish/v1/TaskService", raw).task_service()
  assert_eq(service.resource.json, raw)
  assert_eq(service.completed_task_overwrite_policy.value(), Some("Oldest"))
  assert_eq(service.date_time.value(), Some("2026-01-01T00:00:00Z"))
  assert_eq(service.life_cycle_event_on_task_state_change.value(), Some(true))
  assert_eq(service.service_enabled.value(), Some(true))
  assert_eq(service.task_auto_delete_timeout_minutes.value(), Some(60))
  assert_eq(service.task_monitor_auto_expiry_seconds.value(), Some(300))
  assert_eq(
    service.status.value().map(status => status.health.value()),
    Some(Some("OK")),
  )
  assert_eq(
    service.odata_context.value(),
    Some("/redfish/v1/$metadata#TaskService.TaskService"),
  )
  assert_eq(service.odata_type.value(), Some("#TaskService.v1_3_0.TaskService"))
  assert_eq(service.oem.value(), Some({ "Synthetic": true }))
  assert_eq(@moonredfish.ManualTaskServiceOverWritePolicy, "Manual")
  assert_eq(@moonredfish.OldestTaskServiceOverWritePolicy, "Oldest")
}

///|
async test "empty task service links and selected malformed metadata" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [{}, { "Tasks": null }, { "Tasks": { "@odata.id": "", "href": "" } }] :
      Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/TaskService", raw).task_service()
    let result = service.tasks(client)
    assert_true(result.items is Null && result.failures.is_empty())
    assert_true(service.date_time is Missing)
    assert_true(service.oem is Missing)
  }
  assert_true(
    try {
      ignore(
        @moonredfish.parse_resource("/redfish/v1/TaskService", {
          "@odata.type": false,
        }).task_service(),
      )
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
}

///|
async test "typed task service direct collection and Tasks reads" {
  let body = "{\"Id\":\"TaskService\",\"@odata.type\":\"#TaskService.v1_3_0.TaskService\",\"ServiceEnabled\":true}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let service = client.get_task_service(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    assert_eq(service.service_enabled.value(), Some(true))
    assert_eq(service.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"CompletedTaskOverWritePolicy\":\"Manual\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_task_services(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline service")
      }
      assert_eq(items.length(), 1)
      assert_eq(
        items[0].completed_task_overwrite_policy.value(),
        Some("Manual"),
      )
      assert_true(result.failures.is_empty())
    },
  )
  let collection = "/redfish/v1/TaskService/Tasks"
  let first = collection + "/1"
  let service = @moonredfish.parse_resource("/redfish/v1/TaskService", {
    "Tasks": { "@odata.id": @json.to_json(collection) },
  }).task_service()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[first] = (
    200, "{\"Id\":\"1\",\"TaskState\":\"Completed\",\"TaskStatus\":\"OK\"}",
  )
  routes[collection] = (
    200,
    "{\"Members\":[{\"@odata.id\":\"" +
    first +
    "\"},{\"Id\":\"2\",\"TaskState\":\"Running\"},{\"@odata.id\":\"" +
    first +
    "\"}]}",
  )
  with_query_routes(routes, [collection, first, first], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = service.tasks(client)
    guard result.items is Value(items) else { fail("expected tasks") }
    assert_eq(items.map(task => task.resource.id), [
      Some("1"),
      Some("2"),
      Some("1"),
    ])
    assert_true(result.failures.is_empty())
  })
}
