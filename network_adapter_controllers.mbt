///|
/// Firmware and capabilities reported by one embedded NetworkAdapter controller.
pub struct NetworkAdapterController {
  firmware_package_version : Field[String]
  controller_capabilities : Field[NetworkAdapterControllerCapabilities]
}

///|
/// Counts of physical ports and physical functions reported by the controller.
pub struct NetworkAdapterControllerCapabilities {
  network_port_count : Field[Int64]
  network_device_function_count : Field[Int64]
}

///|
fn decode_adapter_controller_capabilities(
  obj : Json,
) -> NetworkAdapterControllerCapabilities raise RedfishError {
  {
    network_port_count: read_field(obj, "NetworkPortCount", model_integer),
    network_device_function_count: read_field(obj, "NetworkDeviceFunctionCount", model_integer),
  }
}

///|
/// Reads Controllers from this saved adapter in array order, retaining null rows.
pub fn NetworkAdapter::controllers(
  self : NetworkAdapter,
) -> Field[Array[Field[NetworkAdapterController]]] raise RedfishError {
  read_array(self.resource.json, "Controllers", item => {
    match item {
      Null => Null
      row => Value({
        firmware_package_version: read_field(row, "FirmwarePackageVersion", string_value),
        controller_capabilities: read_field(row, "ControllerCapabilities", decode_adapter_controller_capabilities),
      })
    }
  })
}
