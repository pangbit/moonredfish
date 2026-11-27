///|
fn pcie_link_paths(
  owner : Resource,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  match read_field(owner.json, "Links", object_value) {
    Missing => Missing
    Null => Null
    Value(links) => read_array(links, key, link_uri)
  }
}

///|
/// ComputerSystem.PCIeDevices is a top-level array, not a collection link.
pub async fn Client::system_pcie_devices(
  self : Client,
  system : Resource,
) -> Field[Array[PCIeDevice]] {
  self.read_link_array(
    read_array(system.json, "PCIeDevices", link_uri),
    Resource::pcie_device,
  )
}

///|
/// ComputerSystem.PCIeFunctions is a top-level array.
pub async fn Client::system_pcie_functions(
  self : Client,
  system : Resource,
) -> Field[Array[PCIeFunction]] {
  self.read_link_array(
    read_array(system.json, "PCIeFunctions", link_uri),
    Resource::pcie_function,
  )
}

///|
/// Reads the system's advertised PCIe device URIs, retaining successes in array
/// order and failures by URI.
pub async fn SystemInfo::pcie_devices(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[PCIeDevice] {
  let paths = read_array(self.resource.json, "PCIeDevices", link_uri)
  client.get_objects(paths.value().unwrap_or([]), Resource::pcie_device)
}

///|
/// Reads the system's advertised PCIe function URIs with per-member failures.
pub async fn SystemInfo::pcie_functions(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[PCIeFunction] {
  let paths = read_array(self.resource.json, "PCIeFunctions", link_uri)
  client.get_objects(paths.value().unwrap_or([]), Resource::pcie_function)
}

///|
/// Chassis prefers PCIeDevices collection over legacy Links.PCIeDevices.
pub async fn Client::chassis_pcie_devices(
  self : Client,
  chassis : Resource,
) -> Field[Array[PCIeDevice]] {
  let modern = read_field(chassis.json, "PCIeDevices", link_uri)
  match modern {
    Value(_) =>
      match self.linked_members(chassis, "PCIeDevices") {
        Missing => Missing
        Null => Null
        Value(items) => Value(items.map(Resource::pcie_device))
      }
    Missing | Null => {
      let paths = pcie_link_paths(chassis, "PCIeDevices")
      match paths {
        Missing =>
          match modern {
            Null => Null
            _ => Missing
          }
        _ => self.read_link_array(paths, Resource::pcie_device)
      }
    }
  }
}

///|
/// Returns readable devices and per-URI failures. An advertised collection
/// takes precedence over the legacy Links.PCIeDevices array.
pub async fn ChassisInfo::pcie_devices(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[PCIeDevice] {
  if self.resource.link("PCIeDevices") is Some(path) {
    return client.get_collection_objects(path, Resource::pcie_device)
  }
  if pcie_link_paths(self.resource, "PCIeDevices") is Value(paths) &&
    !paths.is_empty() {
    return client.get_objects(paths, Resource::pcie_device)
  }
  { items: Value([]), failures: Map([]), }
}

///|
/// Reads the advertised collection, or legacy function links on older devices.
/// Returns readable functions in service order and failures keyed by URI.
pub async fn PCIeDevice::pcie_functions(
  self : PCIeDevice,
  client : Client,
) -> TypedCollection[PCIeFunction] {
  if self.resource.link("PCIeFunctions") is Some(path) {
    return client.get_collection_objects(path, Resource::pcie_function)
  }
  match pcie_link_paths(self.resource, "PCIeFunctions") {
    Value(paths) => client.get_objects(paths, Resource::pcie_function)
    Missing | Null => { items: Null, failures: Map([]), }
  }
}

///|
/// PCIeDevice prefers nonempty legacy Links.PCIeFunctions over its collection.
pub async fn Client::pcie_functions(
  self : Client,
  device : Resource,
) -> Field[Array[PCIeFunction]] {
  let legacy = pcie_link_paths(device, "PCIeFunctions")
  if legacy is Value(paths) && !paths.is_empty() {
    return self.read_link_array(legacy, Resource::pcie_function)
  }
  match self.linked_members(device, "PCIeFunctions") {
    Missing =>
      match legacy {
        Missing => Missing
        Null => Null
        Value(_) => Value([])
      }
    Null =>
      match legacy {
        Value(_) => Value([])
        _ => Null
      }
    Value(items) => Value(items.map(Resource::pcie_function))
  }
}

///|
/// Follows only PCIeFunction.Links.PCIeDevice, never recursively scans topology.
pub async fn Client::pcie_function_device(
  self : Client,
  function : Resource,
) -> Field[PCIeDevice] {
  match read_field(function.json, "Links", object_value) {
    Missing => Missing
    Null => Null
    Value(links) =>
      match
        self.linked_resource(parse_resource(function.uri, links), "PCIeDevice") {
        Missing => Missing
        Null => Null
        Value(resource) => Value(resource.pcie_device())
      }
  }
}

///|
/// Reads the drives declared by this function in link order, with failures keyed by drive URI.
pub async fn PCIeFunction::drives(
  self : PCIeFunction,
  client : Client,
) -> TypedCollection[Drive] {
  let paths = pcie_link_paths(self.resource, "Drives")
  client.get_objects(paths.value().unwrap_or([]), Resource::drive)
}

///|
/// Returns the exact @odata.id declarations in Links.StorageControllers as saved
/// strings. A row without a string @odata.id keeps its position as None.
/// A reference may identify an embedded array element and is not a request path.
pub fn PCIeFunction::storage_controller_references(
  self : PCIeFunction,
) -> Field[Array[String?]] raise RedfishError {
  nested_field(self.resource.json, "Links", "StorageControllers", value =>
    typed_collection_array(value).map(row => optional_string(row, "@odata.id")),
  )
}
