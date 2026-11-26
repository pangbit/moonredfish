///|
/// Reported function type, capabilities and availability on one physical adapter.
pub struct NetworkDeviceFunction {
  resource : Resource
  technology : Field[String]
  capabilities : Field[Array[Field[String]]]
  device_enabled : Field[Bool]
  virtual_functions_enabled : Field[Bool]
  max_virtual_functions : Field[Int64]
  status : Field[Health]
}

///|
/// Reads selected reported function fields without interpreting protocol settings.
pub fn Resource::network_device_function(
  self : Resource,
) -> NetworkDeviceFunction raise RedfishError {
  let json = self.json
  {
    resource: self,
    technology: read_field(json, "NetDevFuncType", string_value),
    capabilities: read_array(json, "NetDevFuncCapabilities", value => {
      match value {
        Null => Null
        value => Value(string_value(value))
      }
    }),
    device_enabled: read_field(json, "DeviceEnabled", bool_value),
    virtual_functions_enabled: read_field(
      json, "VirtualFunctionsEnabled", bool_value,
    ),
    max_virtual_functions: read_field(json, "MaxVirtualFunctions", model_integer),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Ethernet protocols the saved function reports as supported by its hardware or firmware.
pub fn NetworkDeviceFunction::ethernet_additional_protocols(
  self : NetworkDeviceFunction,
) -> Field[Array[Field[String]]] raise RedfishError {
  nested_field(self.resource.json, "Ethernet", "AdditionalProtocols", items => {
    typed_collection_array(items).map(nullable_string_value)
  })
}

///|
/// Ethernet hardware MTU used as a driver boot default and the function's supported maximum.
pub struct EthernetFunctionMTU {
  mtu_size_bytes : Field[Int64]
  mtu_size_maximum_bytes : Field[Int64]
}

///|
/// Reads the two MTU sizes in the saved network device function's Ethernet object.
pub fn NetworkDeviceFunction::ethernet_mtu(
  self : NetworkDeviceFunction,
) -> Field[EthernetFunctionMTU] raise RedfishError {
  read_field(self.resource.json, "Ethernet", ethernet => {
    {
      mtu_size_bytes: read_field(ethernet, "MTUSize", model_integer),
      mtu_size_maximum_bytes: read_field(ethernet, "MTUSizeMaximum", model_integer),
    }
  })
}

///|
/// Configured and supported MTU sizes reported by the saved InfiniBand function.
pub struct InfiniBandMTU {
  mtu_size_bytes : Field[Int64]
  supported_mtu_sizes_bytes : Field[Array[Field[Int64]]]
}

///|
/// Reads only the two MTU properties of the function's InfiniBand object.
pub fn NetworkDeviceFunction::infiniband_mtu(
  self : NetworkDeviceFunction,
) -> Field[InfiniBandMTU] raise RedfishError {
  read_field(self.resource.json, "InfiniBand", ib => {
    {
      mtu_size_bytes: read_field(ib, "MTUSize", model_integer),
      supported_mtu_sizes_bytes: read_nullable_items(
        ib, "SupportedMTUSizes", model_integer,
      ),
    }
  })
}

///|
/// Reads the allocated virtual-function count reported by this saved function.
pub fn NetworkDeviceFunction::virtual_function_allocation(
  self : NetworkDeviceFunction,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "VirtualFunctionAllocation", exact_storage_inventory_count)
}

///|
/// Burst and sustained limits reported for one data direction on the function.
pub struct NetworkDeviceFunctionLimit {
  direction : Field[String]
  burst_bytes_per_second : Field[Int64]
  sustained_bytes_per_second : Field[Int64]
  burst_packets_per_second : Field[Int64]
  sustained_packets_per_second : Field[Int64]
}

///|
/// Reads the saved Limits array in report order.
pub fn NetworkDeviceFunction::limits(
  self : NetworkDeviceFunction,
) -> Field[Array[Field[NetworkDeviceFunctionLimit]]] raise RedfishError {
  read_array(self.resource.json, "Limits", item => {
    match item {
      Null => Null
      row => Value({
        direction: read_field(row, "Direction", string_value),
        burst_bytes_per_second: read_field(row, "BurstBytesPerSecond", model_integer),
        sustained_bytes_per_second: read_field(row, "SustainedBytesPerSecond", model_integer),
        burst_packets_per_second: read_field(row, "BurstPacketsPerSecond", model_integer),
        sustained_packets_per_second: read_field(row, "SustainedPacketsPerSecond", model_integer),
      })
    }
  })
}

///|
/// Reads an already-known NetworkDeviceFunction URI.
pub async fn Client::get_network_device_function(
  self : Client,
  path : String,
) -> NetworkDeviceFunction {
  self.get(path).network_device_function()
}

///|
/// Lists network device functions expressly declared by this adapter.
pub async fn NetworkAdapter::network_device_functions(
  self : NetworkAdapter,
  client : Client,
) -> TypedCollection[NetworkDeviceFunction] {
  let navigation = { ..client, default_query_options: [], }
  let uri = read_field(self.resource.json, "NetworkDeviceFunctions", link_uri)
  navigation.get_collection_objects(
    uri.value().unwrap_or(""),
    Resource::network_device_function,
  )
}

///|
/// Reads the reported count for the modern Port list on this saved function.
pub fn NetworkDeviceFunction::assignable_physical_network_ports_count(
  self : NetworkDeviceFunction,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "AssignablePhysicalNetworkPorts@odata.count", exact_storage_inventory_count)
}

///|
/// Reads the reported count for the legacy NetworkPort list on this saved function.
pub fn NetworkDeviceFunction::assignable_physical_ports_count(
  self : NetworkDeviceFunction,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "AssignablePhysicalPorts@odata.count", exact_storage_inventory_count)
}

///|
/// Returns only the modern assignment declaration, without visiting the port.
pub fn NetworkDeviceFunction::assigned_port_uri(
  self : NetworkDeviceFunction,
) -> Field[String] raise RedfishError {
  nested_field(
    self.resource.json,
    "Links",
    "PhysicalNetworkPortAssignment",
    link_uri,
  )
}

///|
/// Reads the single already-assigned Port, not the list of assignable ports.
pub async fn NetworkDeviceFunction::assigned_port(
  self : NetworkDeviceFunction,
  client : Client,
) -> Field[Port] {
  match self.assigned_port_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.read_service_resource(uri).port())
  }
}

///|
/// Returns the explicit PCIe association without consulting either collection.
pub fn NetworkDeviceFunction::pcie_function_uri(
  self : NetworkDeviceFunction,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "PCIeFunction", link_uri)
}

///|
/// Reads only the PCIe function explicitly associated with this network function.
pub async fn NetworkDeviceFunction::pcie_function(
  self : NetworkDeviceFunction,
  client : Client,
) -> Field[PCIeFunction] {
  match self.pcie_function_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.read_service_resource(uri).pcie_function())
  }
}

///|
/// Returns the declared network-function link array, not an adapter collection.
pub fn PCIeFunction::network_device_function_uris(
  self : PCIeFunction,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "NetworkDeviceFunctions", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the network functions declared by this PCIe function, without recursion.
pub async fn PCIeFunction::network_device_functions(
  self : PCIeFunction,
  client : Client,
) -> TypedCollection[NetworkDeviceFunction] {
  let paths = self.network_device_function_uris()
  client.get_objects(paths.value().unwrap_or([]), Resource::network_device_function)
}
