///|
fn settings_message_json(item : @moonredfish.Message) -> Json {
  {
    "MessageId": parity_value(item.message_id),
    "Message": parity_value(item.message),
    "Severity": parity_value(item.severity),
  }
}

///|
fn settings_messages_json(
  field : @moonredfish.Field[Array[@moonredfish.Message]],
) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(items) =>
      {
        "state": "value",
        "value": @json.to_json(items.map(settings_message_json)),
      }
  }
}

///|
fn settings_json(item : @moonredfish.Settings) -> Json {
  {
    "ETag": parity_value(item.etag),
    "Messages": settings_messages_json(item.messages),
    "SettingsObject": parity_value(item.settings_object),
    "SupportedApplyTimes": account_strings(item.supported_apply_times),
    "Time": parity_value(item.time),
  }
}

///|
fn maintenance_window_json(item : @moonredfish.MaintenanceWindow) -> Json {
  {
    "MaintenanceWindowDurationInSeconds": policy_unsigned_json(
      item.maintenance_window_duration_in_seconds,
    ),
    "MaintenanceWindowStartTime": parity_value(
      item.maintenance_window_start_time,
    ),
  }
}

///|
fn operation_apply_time_json(
  item : @moonredfish.OperationApplyTimeSupport,
) -> Json {
  {
    "MaintenanceWindowDurationInSeconds": policy_unsigned_json(
      item.maintenance_window_duration_in_seconds,
    ),
    "MaintenanceWindowStartTime": parity_value(
      item.maintenance_window_start_time,
    ),
    "SupportedValues": account_strings(item.supported_values),
  }
}

///|
fn preferred_apply_time_json(item : @moonredfish.PreferredApplyTime) -> Json {
  {
    "ApplyTime": parity_value(item.apply_time),
    "MaintenanceWindowDurationInSeconds": policy_unsigned_json(
      item.maintenance_window_duration_in_seconds,
    ),
    "MaintenanceWindowStartTime": parity_value(
      item.maintenance_window_start_time,
    ),
  }
}

///|
fn settings_link_observation(
  field : @moonredfish.Field[@moonredfish.Resource],
) -> Json {
  {
    "ok": true,
    "error": "",
    "value": certificate_singleton_json(field, task_entity_json),
  }
}

///|
async fn settings_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SettingsReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid settings manifest")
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
      fail("invalid settings case")
    }
    out[id] = try {
      if operation == "settings_link" {
        let settings = @moonredfish.Settings::from_json(c.get(uri).json)
        settings_link_observation(settings.maintenance_window_resource(c))
      } else if operation == "operation_link" {
        let support = @moonredfish.OperationApplyTimeSupport::from_json(
          c.get(uri).json,
        )
        settings_link_observation(support.maintenance_window_resource(c))
      } else {
        let raw = c.get(uri).json
        let value = match operation {
          "settings" => settings_json(@moonredfish.Settings::from_json(raw))
          "operation" =>
            operation_apply_time_json(
              @moonredfish.OperationApplyTimeSupport::from_json(raw),
            )
          "window" =>
            maintenance_window_json(
              @moonredfish.MaintenanceWindow::from_json(raw),
            )
          "preferred" =>
            preferred_apply_time_json(
              @moonredfish.PreferredApplyTime::from_json(raw),
            )
          _ => fail("unexpected settings operation")
        }
        { "ok": true, "error": "", "value": value }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected settings error")
    }
  }
  { "cases": @json.to_json(out) }
}
