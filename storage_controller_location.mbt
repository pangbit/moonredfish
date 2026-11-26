///|
/// The service label and part location context reported by a drive or controller.
pub struct StorageLocation {
  service_label : Field[String]
  part_location_context : Field[String]
}

///|
/// The controller SDK's name for its reported storage location.
pub type StorageControllerLocation = StorageLocation

///|
fn parse_storage_location(
  location : Json,
) -> StorageLocation raise RedfishError {
  {
    service_label: part_location_service_label(location),
    part_location_context: read_field(
      location, "PartLocationContext", string_value,
    ),
  }
}

///|
/// Reads the controller's own Location, retaining an explicitly empty object.
pub fn StorageController::location(
  self : StorageController,
) -> Field[StorageControllerLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_storage_location)
}

///|
/// Reads the drive's legacy Location array in declaration order.
pub fn Drive::locations(
  self : Drive,
) -> Field[Array[Field[StorageLocation]]] raise RedfishError {
  read_array(self.resource.json, "Location", row => {
    match row {
      Null => Null
      _ => Value(parse_storage_location(row))
    }
  })
}

///|
/// Reads the drive's reported PhysicalLocation object.
pub fn Drive::physical_location(
  self : Drive,
) -> Field[StorageLocation] raise RedfishError {
  read_field(self.resource.json, "PhysicalLocation", parse_storage_location)
}
