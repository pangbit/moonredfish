///|
/// Returns the drive's explicit enclosure, not a chassis inferred from its URI.
pub fn Drive::containing_chassis_uri(
  self : Drive,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Chassis", link_uri)
}

///|
/// Reads only this drive's declared containing chassis summary.
pub async fn Drive::containing_chassis(
  self : Drive,
  client : Client,
) -> Field[ChassisInfo] {
  match self.containing_chassis_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).chassis_info())
  }
}

///|
/// Returns the drive's separately declared storage subsystem.
pub fn Drive::storage_subsystem_uri(
  self : Drive,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Storage", link_uri)
}

///|
/// Reads the declared storage subsystem without navigating its inventories.
pub async fn Drive::storage_subsystem(
  self : Drive,
  client : Client,
) -> Field[Storage] {
  match self.storage_subsystem_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).storage())
  }
}
