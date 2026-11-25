///|
/// Returns the drive's reported ability, not the state of its data.
pub fn Drive::encryption_ability(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EncryptionAbility", string_value)
}

///|
/// Returns the reported encryption status text without changing the drive.
pub fn Drive::encryption_status(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EncryptionStatus", string_value)
}
