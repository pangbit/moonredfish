///|
/// The service label and enclosure context reported on a storage controller.
pub struct StorageControllerLocation {
  service_label : Field[String]
  part_location_context : Field[String]
}

///|
/// Reads the controller's own Location, retaining an explicitly empty object.
pub fn StorageController::location(
  self : StorageController,
) -> Field[StorageControllerLocation] raise RedfishError {
  read_field(self.resource.json, "Location", location => {
    service_label: part_location_service_label(location),
    part_location_context: read_field(
      location, "PartLocationContext", string_value,
    ),
  })
}
