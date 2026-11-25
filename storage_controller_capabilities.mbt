///|
/// Returns protocols reported for communicating with this controller.
pub fn StorageController::supported_controller_protocols(
  self : StorageController,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "SupportedControllerProtocols", string_value)
}

///|
/// Returns protocols reported for communicating with attached devices.
pub fn StorageController::supported_device_protocols(
  self : StorageController,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "SupportedDeviceProtocols", string_value)
}

///|
/// Returns the controller's reported RAID types, not the layouts in use.
pub fn StorageController::supported_raid_types(
  self : StorageController,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "SupportedRAIDTypes", value => {
    match value {
      Null => Null
      value => Value(string_value(value))
    }
  })
}
