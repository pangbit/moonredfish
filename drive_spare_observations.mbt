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
