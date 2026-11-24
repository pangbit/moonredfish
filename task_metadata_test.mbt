///|
test "task metadata states and non-secret payload fields" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#Task.Task",
    "@odata.type": "#Task.v1_7_4.Task",
    "Oem": { "Synthetic": true },
    "TaskState": "Completed",
    "Payload": {
      "HttpOperation": "POST",
      "TargetUri": "/redfish/v1/Systems/1",
      "HttpHeaders": ["Authorization: synthetic-not-for-output"],
      "JsonBody": "{\"Password\":\"synthetic-not-for-output\"}",
    },
  }
  let task = @moonredfish.parse_resource("/redfish/v1/TaskService/Tasks/1", raw).task()
  assert_eq(task.resource.json, raw)
  assert_eq(task.task_state.value(), Some("Completed"))
  assert_eq(task.odata_context.value(), Some("/redfish/v1/$metadata#Task.Task"))
  assert_eq(task.odata_type.value(), Some("#Task.v1_7_4.Task"))
  assert_eq(task.oem.value(), Some({ "Synthetic": true }))
  assert_eq(task.payload.http_operation.value(), Some("POST"))
  assert_eq(task.payload.target_uri.value(), Some("/redfish/v1/Systems/1"))
  assert_eq(
    [
      @moonredfish.NewTaskState,
      @moonredfish.StartingTaskState,
      @moonredfish.RunningTaskState,
      @moonredfish.SuspendedTaskState,
      @moonredfish.InterruptedTaskState,
      @moonredfish.PendingTaskState,
      @moonredfish.StoppingTaskState,
      @moonredfish.CompletedTaskState,
      @moonredfish.KilledTaskState,
      @moonredfish.ExceptionTaskState,
      @moonredfish.ServiceTaskState,
      @moonredfish.CancellingTaskState,
      @moonredfish.CancelledTaskState,
    ],
    [
      "New", "Starting", "Running", "Suspended", "Interrupted", "Pending", "Stopping",
      "Completed", "Killed", "Exception", "Service", "Cancelling", "Cancelled",
    ],
  )
}

///|
async test "task payload defaults malformed fields and empty navigation" {
  for raw in ([{}, { "Payload": null }] : Array[Json]) {
    let task = @moonredfish.parse_resource(
      "/redfish/v1/TaskService/Tasks/1", raw,
    ).task()
    assert_eq(task.payload.http_operation.value(), Some(""))
    assert_eq(task.payload.target_uri.value(), Some(""))
    assert_true(task.oem is Missing)
  }
  for
    raw in (
      [
        { "@odata.type": false },
        { "Payload": true },
        { "Payload": { "HttpOperation": 1 } },
        { "Payload": { "TargetUri": false } },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/TaskService/Tasks/1", raw).task(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let task = @moonredfish.parse_resource("/redfish/v1/TaskService/Tasks/1", {}).task()
  let sub_tasks = task.sub_tasks(client)
  let created = task.created_resources(client)
  assert_true(sub_tasks.items is Null && sub_tasks.failures.is_empty())
  assert_true(created.items is Null && created.failures.is_empty())
}

///|
async test "typed task direct collection subtask and created-resource reads" {
  let body = "{\"Id\":\"1\",\"@odata.type\":\"#Task.v1_7_4.Task\",\"TaskState\":\"Completed\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let task = client.get_task("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(task.task_state.value(), Some("Completed"))
    assert_eq(task.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"TaskState\":\"Running\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_tasks(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else { fail("expected inline task") }
      assert_eq(items.length(), 1)
      assert_eq(items[0].task_state.value(), Some("Running"))
      assert_true(result.failures.is_empty())
    },
  )
  let collection = "/redfish/v1/TaskService/Tasks/1/SubTasks"
  let sub_task = collection + "/2"
  let created = "/redfish/v1/Systems/1"
  let task = @moonredfish.parse_resource("/redfish/v1/TaskService/Tasks/1", {
    "SubTasks": { "@odata.id": @json.to_json(collection) },
    "Links": {
      "CreatedResources": [
        { "@odata.id": @json.to_json(created) },
        { "@odata.id": @json.to_json(created) },
      ],
    },
  }).task()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[collection] = (
    200,
    "{\"Members\":[{\"@odata.id\":\"" + sub_task + "\"}]}",
  )
  routes[sub_task] = (200, "{\"Id\":\"2\",\"TaskState\":\"Completed\"}")
  routes[created] = (200, "{\"Id\":\"System\",\"Name\":\"Synthetic System\"}")
  with_query_routes(routes, [collection, sub_task, created, created], async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let sub_tasks = task.sub_tasks(client)
    guard sub_tasks.items is Value(items) else { fail("expected subtask") }
    assert_eq(items.map(item => item.resource.id), [Some("2")])
    let resources = task.created_resources(client)
    guard resources.items is Value(items) else {
      fail("expected created resources")
    }
    assert_eq(items.length(), 2)
    assert_eq(items.map(item => item.id), [Some("System"), Some("System")])
    assert_true(sub_tasks.failures.is_empty() && resources.failures.is_empty())
  })
}
