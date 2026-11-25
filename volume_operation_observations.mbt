///|
/// Selected progress metadata from a volume's report, not a callable action.
pub struct VolumeOperationObservation {
  operation_type : Field[String]
  legacy_name : Field[String]
  percentage_complete : Field[Int64]
}

///|
/// Returns reported inline operation entries without polling or acting on them.
pub fn Volume::operation_observations(
  self : Volume,
) -> Field[Array[VolumeOperationObservation]] raise RedfishError {
  read_array(self.resource.json, "Operations", value => {
    {
      operation_type: read_field(value, "Operation", string_value),
      legacy_name: read_field(value, "OperationName", string_value),
      percentage_complete: read_field(value, "PercentageComplete", model_integer),
    }
  })
}
