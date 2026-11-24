///|
/// Reported operation apply-time support; no create, delete or action is performed.
pub struct OperationApplyTimeSupport {
  json : Json
  maintenance_window_duration_in_seconds : Field[UInt64]
  maintenance_window_start_time : Field[String]
  supported_values : Field[Array[OperationApplyTime]]
  priv maintenance_window_path : String
}

///|
/// Decodes operation apply-time metadata without invoking an operation.
///
/// ```mbt check
/// test {
///   let support = @moonredfish.OperationApplyTimeSupport::from_json({
///     "MaintenanceWindowDurationInSeconds": 300,
///     "MaintenanceWindowResource": { "@odata.id": "/redfish/v1/Systems/1" },
///     "SupportedValues": ["Immediate", "OnTargetReset"],
///   })
///   assert_eq(support.maintenance_window_duration_in_seconds.value(), Some(300UL))
///   assert_eq(
///     support.supported_values.value(),
///     Some(["Immediate", "OnTargetReset"]),
///   )
///   let read = async fn(client : @moonredfish.Client) {
///     ignore(support.maintenance_window_resource(client))
///   }
///   ignore(read)
/// }
/// ```
pub fn OperationApplyTimeSupport::from_json(
  value : Json,
) -> OperationApplyTimeSupport raise RedfishError {
  require_object(value)
  let maintenance_window_path = match value {
    { "MaintenanceWindowResource": target, .. } => collection_link(target)
    _ => ""
  }
  {
    json: value,
    maintenance_window_duration_in_seconds: model_uint(
      value, "MaintenanceWindowDurationInSeconds",
    ),
    maintenance_window_start_time: model_string(
      value, "MaintenanceWindowStartTime",
    ),
    supported_values: model_strings(value, "SupportedValues"),
    maintenance_window_path,
  }
}
