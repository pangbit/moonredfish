///|
/// Returns the volume's reported encryption state, not an assessment of the data.
pub fn Volume::encrypted(self : Volume) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Encrypted", bool_value)
}

///|
/// Returns reported encryption type names without requesting keys or contents.
pub fn Volume::encryption_types(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "EncryptionTypes", string_value)
}
