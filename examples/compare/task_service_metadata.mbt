///|
fn task_service_metadata_json(item : @moonredfish.TaskService) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "CompletedTaskOverWritePolicy": parity_value(
        item.completed_task_overwrite_policy,
      ),
      "DateTime": parity_value(item.date_time),
      "LifeCycleEventOnTaskStateChange": parity_value(
        item.life_cycle_event_on_task_state_change,
      ),
      "ServiceEnabled": parity_value(item.service_enabled),
      "TaskAutoDeleteTimeoutMinutes": parity_value(
        item.task_auto_delete_timeout_minutes,
      ),
      "TaskMonitorAutoExpirySeconds": parity_value(
        item.task_monitor_auto_expiry_seconds,
      ),
      "Status": pcie_health(item.status),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
fn task_service_task_json(item : @moonredfish.Task) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "TaskState": parity_value(item.task_state),
    "TaskStatus": parity_value(item.task_status),
    "PercentComplete": parity_value(item.percent_complete),
    "HidePayload": parity_value(item.hide_payload),
  }
}

///|
async fn task_service_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/TaskServiceReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid task service manifest")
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
      fail("invalid task service case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_task_services(uri),
        task_service_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "tasks" {
        let service = c.get_task_service(uri)
        typed_collection_json(service.tasks(c), task_service_task_json)
      } else {
        {
          "ok": true,
          "error": "",
          "value": task_service_metadata_json(c.get_task_service(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected task service error")
    }
  }
  { "cases": @json.to_json(out) }
}
