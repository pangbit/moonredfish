///|
/// Returns the drive's reported spare type, independent of volume/pool relations.
pub fn Drive::hot_spare_type(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "HotspareType", string_value)
}

///|
/// Returns the drive's reported indicator state, without controlling it.
pub fn Drive::status_indicator(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "StatusIndicator", string_value)
}

///|
/// Locator state reported for this drive.
pub fn Drive::location_indicator_active(self : Drive) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LocationIndicatorActive", bool_value)
}

///|
/// Legacy locator text reported by the drive, deprecated in Drive v1.11.0.
pub fn Drive::indicator_led(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "IndicatorLED", string_value)
}

///|
/// Whether the system reported readiness to remove this drive at capture time.
pub fn Drive::ready_to_remove(self : Drive) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ReadyToRemove", bool_value)
}

///|
/// Whether this drive reported its write cache enabled.
pub fn Drive::write_cache_enabled(self : Drive) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "WriteCacheEnabled", bool_value)
}

///|
/// Reported replacement policy for a commissioned hot spare.
pub fn Drive::hot_spare_replacement_mode(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "HotspareReplacementMode", string_value)
}
