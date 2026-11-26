///|
/// Inventory reported by a member of the legacy NetworkPort collection.
pub struct NetworkPort {
  resource : Resource
  physical_port_number : Field[String]
  link_status : Field[String]
  current_link_speed_mbps : Field[Int64]
  status : Field[Health]
  associated_network_addresses : Field[Array[Field[String]]]
}

///|
/// Reads the saved NetworkPort fields, including the current speed in Mbps.
pub fn Resource::network_port(
  self : Resource,
) -> NetworkPort raise RedfishError {
  {
    resource: self,
    physical_port_number: read_field(
      self.json,
      "PhysicalPortNumber",
      string_value,
    ),
    link_status: read_field(self.json, "LinkStatus", string_value),
    current_link_speed_mbps: read_field(
      self.json,
      "CurrentLinkSpeedMbps",
      model_integer,
    ),
    status: read_field(self.json, "Status", parse_health),
    associated_network_addresses: read_array(
      self.json,
      "AssociatedNetworkAddresses",
      entry => {
        match entry {
          Null => Null
          value => Value(string_value(value))
        }
      },
    ),
  }
}

///|
/// Reads the configured link technology reported by this legacy port.
pub fn NetworkPort::active_link_technology(
  self : NetworkPort,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ActiveLinkTechnology", string_value)
}

///|
/// Reads this port's local IEEE 802.3x flow control setting.
pub fn NetworkPort::flow_control_configuration(
  self : NetworkPort,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "FlowControlConfiguration", string_value)
}

///|
/// Reads the Ethernet flow control behavior this port reports negotiating with its partner.
pub fn NetworkPort::flow_control_status(
  self : NetworkPort,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "FlowControlStatus", string_value)
}

///|
/// Reads this port's reported maximum frame size in bytes.
pub fn NetworkPort::max_frame_size_bytes(
  self : NetworkPort,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "MaxFrameSize", model_integer)
}

///|
/// Reads the largest MTU configurable on this port, in bytes.
pub fn NetworkPort::port_maximum_mtu_bytes(
  self : NetworkPort,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "PortMaximumMTU", model_integer)
}

///|
/// Reads whether this port reports enough signal on enough lanes to establish a link.
pub fn NetworkPort::signal_detected(
  self : NetworkPort,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "SignalDetected", bool_value)
}

///|
/// Lists only the NetworkPorts collection declared by this adapter.
pub async fn NetworkAdapter::network_ports(
  self : NetworkAdapter,
  client : Client,
) -> TypedCollection[NetworkPort] {
  let path = self.resource.link("NetworkPorts").unwrap_or("")
  client.get_collection_objects(path, Resource::network_port)
}
