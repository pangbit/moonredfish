///|
/// Reported settings metadata. SettingsObject is a URI, never a write request.
pub struct Settings {
  json : Json
  etag : Field[String]
  messages : Field[Array[Message]]
  settings_object : Field[String]
  supported_apply_times : Field[Array[SettingsApplyTime]]
  time : Field[String]
  priv maintenance_window_path : String
}

///|
/// Decodes Settings and selected Message data without applying any settings.
///
/// ```mbt check
/// test {
///   let settings = @moonredfish.Settings::from_json({
///     "ETag": "synthetic-etag",
///     "SettingsObject": { "@odata.id": "/redfish/v1/Systems/1/Settings" },
///     "SupportedApplyTimes": ["Immediate", "OnReset"],
///   })
///   assert_eq(settings.etag.value(), Some("synthetic-etag"))
///   assert_eq(
///     settings.settings_object.value(),
///     Some("/redfish/v1/Systems/1/Settings"),
///   )
///   assert_eq(
///     settings.supported_apply_times.value(),
///     Some(["Immediate", "OnReset"]),
///   )
/// }
/// ```
pub fn Settings::from_json(value : Json) -> Settings raise RedfishError {
  require_object(value)
  let maintenance_window_path = match value {
    { "MaintenanceWindowResource": target, .. } => collection_link(target)
    _ => ""
  }
  let settings_object = match value {
    { "SettingsObject": target, .. } => collection_link(target)
    _ => ""
  }
  {
    json: value,
    etag: model_string(value, "ETag"),
    messages: match read_array(value, "Messages", parse_message) {
      Missing | Null => Null
      Value(items) => Value(items)
    },
    settings_object: Value(settings_object),
    supported_apply_times: model_strings(value, "SupportedApplyTimes"),
    time: model_string(value, "Time"),
    maintenance_window_path,
  }
}

///|
/// Reported maintenance-window settings; no operation is scheduled.
pub struct MaintenanceWindow {
  json : Json
  maintenance_window_duration_in_seconds : Field[UInt64]
  maintenance_window_start_time : Field[String]
}

///|
/// Decodes a MaintenanceWindow object with exact UInt64 duration parsing.
///
/// ```mbt check
/// test {
///   let window = @moonredfish.MaintenanceWindow::from_json({
///     "MaintenanceWindowDurationInSeconds": 600,
///     "MaintenanceWindowStartTime": "2026-01-01T00:00:00Z",
///   })
///   assert_eq(window.maintenance_window_duration_in_seconds.value(), Some(600UL))
///   assert_eq(
///     window.maintenance_window_start_time.value(),
///     Some("2026-01-01T00:00:00Z"),
///   )
/// }
/// ```
pub fn MaintenanceWindow::from_json(
  value : Json,
) -> MaintenanceWindow raise RedfishError {
  require_object(value)
  {
    json: value,
    maintenance_window_duration_in_seconds: model_uint(
      value, "MaintenanceWindowDurationInSeconds",
    ),
    maintenance_window_start_time: model_string(
      value, "MaintenanceWindowStartTime",
    ),
  }
}

///|
/// Reported preferred apply-time values, not a request to apply them.
pub struct PreferredApplyTime {
  json : Json
  apply_time : Field[SettingsApplyTime]
  maintenance_window_duration_in_seconds : Field[UInt64]
  maintenance_window_start_time : Field[String]
}

///|
/// Decodes PreferredApplyTime without scheduling or performing an operation.
///
/// ```mbt check
/// test {
///   let preferred = @moonredfish.PreferredApplyTime::from_json({
///     "ApplyTime": "OnReset",
///     "MaintenanceWindowDurationInSeconds": 60,
///   })
///   assert_eq(
///     preferred.apply_time.value(),
///     Some(@moonredfish.OnResetSettingsApplyTime),
///   )
///   assert_eq(
///     preferred.maintenance_window_duration_in_seconds.value(),
///     Some(60UL),
///   )
/// }
/// ```
pub fn PreferredApplyTime::from_json(
  value : Json,
) -> PreferredApplyTime raise RedfishError {
  require_object(value)
  {
    json: value,
    apply_time: model_string(value, "ApplyTime"),
    maintenance_window_duration_in_seconds: model_uint(
      value, "MaintenanceWindowDurationInSeconds",
    ),
    maintenance_window_start_time: model_string(
      value, "MaintenanceWindowStartTime",
    ),
  }
}
