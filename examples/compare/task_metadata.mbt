///|
fn task_metadata_json(item : @moonredfish.Task) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "EndTime": parity_value(item.end_time),
      "EstimatedDuration": parity_value(item.estimated_duration),
      "StartTime": parity_value(item.start_time),
      "TaskMonitor": parity_value(item.task_monitor),
      "TaskState": parity_value(item.task_state),
      "TaskStatus": parity_value(item.task_status),
      "HidePayload": parity_value(item.hide_payload),
      "PercentComplete": parity_value(item.percent_complete),
      "Messages": task_items(item.messages, task_message_json),
      "Payload": {
        "HttpOperation": parity_value(item.payload.http_operation),
        "TargetUri": parity_value(item.payload.target_uri),
      },
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
    },
  }
}

///|
async fn task_metadata_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/TaskReadTests").json is { "Cases": Array(cases), .. } else {
    fail("invalid task manifest")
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
      fail("invalid task case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_tasks(uri),
        task_metadata_json,
      )
      continue
    }
    out[id] = try {
      if operation == "subtasks" {
        let task = c.get_task(uri)
        typed_collection_json(task.sub_tasks(c), task_metadata_json)
      } else if operation == "created" {
        let task = c.get_task(uri)
        typed_collection_json(task.created_resources(c), task_entity_json)
      } else {
        {
          "ok": true,
          "error": "",
          "value": task_metadata_json(c.get_task(uri)),
        }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected task error")
    }
  }
  { "cases": @json.to_json(out) }
}
