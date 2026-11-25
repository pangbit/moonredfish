///|
/// Returns the volume's reported read-cache policy without interpreting it.
pub fn Volume::read_cache_policy(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ReadCachePolicy", string_value)
}

///|
/// Returns the volume's reported write-cache policy, not its current state.
pub fn Volume::write_cache_policy(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "WriteCachePolicy", string_value)
}

///|
/// Returns the volume's reported current write-cache state, independently of policy.
pub fn Volume::write_cache_state(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "WriteCacheState", string_value)
}

///|
/// Returns the reported RAID write-hole protection policy without testing it.
pub fn Volume::write_hole_protection_policy(
  self : Volume,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "WriteHoleProtectionPolicy", string_value)
}
