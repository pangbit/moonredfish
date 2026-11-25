///|
/// Selected inline progress data already reported by a drive, not an action.
pub struct DriveOperationObservation {
  operation_type : Field[String]
  legacy_name : Field[String]
  percentage_complete : Field[UInt64]
}

///|
/// Reads inline drive operation observations without following tasks or issuing commands.
pub fn Drive::operation_observations(
  self : Drive,
) -> Field[Array[DriveOperationObservation]] raise RedfishError {
  read_array(self.resource.json, "Operations", value => {
    {
      operation_type: read_field(value, "Operation", string_value),
      legacy_name: read_field(value, "OperationName", string_value),
      percentage_complete: read_field(value, "PercentageComplete", model_unsigned),
    }
  })
}
