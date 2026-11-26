///|
/// A durable name and the format reported for that name on a volume.
pub struct VolumeIdentifier {
  durable_name : Field[String]
  durable_name_format : Field[String]
}

///|
/// Decodes the inline Identifiers array in order, preserving duplicate and null rows.
pub fn Volume::identifiers(
  self : Volume,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  read_array(self.resource.json, "Identifiers", row => {
    match row {
      Null => Null
      _ =>
        Value({
          durable_name: read_field(row, "DurableName", string_value),
          durable_name_format: read_field(
            row, "DurableNameFormat", string_value,
          ),
        })
    }
  })
}
