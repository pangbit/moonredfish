///|
/// The storage SDK's name for a reported component location.
pub type StorageLocation = ComponentLocation

///|
/// The controller SDK's name for its reported location.
pub type StorageControllerLocation = ComponentLocation

///|
/// Reads the controller's own Location, retaining an explicitly empty object.
pub fn StorageController::location(
  self : StorageController,
) -> Field[StorageControllerLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the drive's legacy Location array in declaration order.
pub fn Drive::locations(
  self : Drive,
) -> Field[Array[Field[StorageLocation]]] raise RedfishError {
  read_array(self.resource.json, "Location", row => {
    match row {
      Null => Null
      _ => Value(parse_component_location(row))
    }
  })
}

///|
/// Reads the drive's reported PhysicalLocation object.
pub fn Drive::physical_location(
  self : Drive,
) -> Field[StorageLocation] raise RedfishError {
  read_field(self.resource.json, "PhysicalLocation", parse_component_location)
}
