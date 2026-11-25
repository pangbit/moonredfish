///|
/// Returns the drive's reported PCIe function links without opening them.
pub fn Drive::pcie_function_uris(
  self : Drive,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "PCIeFunctions", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only directly declared PCIe function summaries for this drive.
pub async fn Drive::pcie_functions(
  self : Drive,
  client : Client,
) -> TypedCollection[PCIeFunction] {
  client.get_objects(
    self.pcie_function_uris().value().unwrap_or([]),
    Resource::pcie_function,
  )
}

///|
/// Returns only the drive's own declared network device functions.
pub fn Drive::network_device_function_uris(
  self : Drive,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "NetworkDeviceFunctions", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only these network function summaries; does not open endpoints or settings.
pub async fn Drive::network_device_functions(
  self : Drive,
  client : Client,
) -> TypedCollection[NetworkDeviceFunction] {
  client.get_objects(
    self.network_device_function_uris().value().unwrap_or([]),
    Resource::network_device_function,
  )
}
