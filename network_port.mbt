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
/// Lists only the NetworkPorts collection declared by this adapter.
pub async fn NetworkAdapter::network_ports(
  self : NetworkAdapter,
  client : Client,
) -> TypedCollection[NetworkPort] {
  let path = self.resource.link("NetworkPorts").unwrap_or("")
  client.get_collection_objects(path, Resource::network_port)
}
