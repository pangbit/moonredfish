///|
/// The technology and advertised integer speeds from one NetworkPort capability row.
pub struct NetworkPortLinkCapability {
  link_network_technology : Field[String]
  capable_link_speed_mbps : Field[Array[Field[Int64]]]
}

///|
/// The technology and advertised speeds from one Port link configuration row.
pub struct PortLinkConfiguration {
  link_network_technology : Field[String]
  capable_link_speed_gbps : Field[Array[Field[Double]]]
}

///|
fn[T] read_nullable_items(
  json : Json,
  key : String,
  decode : (Json) -> T raise RedfishError,
) -> Field[Array[Field[T]]] raise RedfishError {
  read_array(json, key, value => {
    match value {
      Null => Null
      value => Value(decode(value))
    }
  })
}

///|
/// Reads the legacy port's declared capability rows in order.
pub fn NetworkPort::supported_link_capabilities(
  self : NetworkPort,
) -> Field[Array[Field[NetworkPortLinkCapability]]] raise RedfishError {
  read_nullable_items(self.resource.json, "SupportedLinkCapabilities", row => {
    link_network_technology: read_field(
      row, "LinkNetworkTechnology", string_value,
    ),
    capable_link_speed_mbps: read_nullable_items(
      row, "CapableLinkSpeedMbps", model_integer,
    ),
  })
}

///|
/// Reads the speed capabilities in this modern port's declared configurations.
pub fn Port::link_configuration(
  self : Port,
) -> Field[Array[Field[PortLinkConfiguration]]] raise RedfishError {
  read_nullable_items(self.resource.json, "LinkConfiguration", row => {
    link_network_technology: read_field(
      row, "LinkNetworkTechnology", string_value,
    ),
    capable_link_speed_gbps: read_nullable_items(
      row, "CapableLinkSpeedGbps", number_value,
    ),
  })
}
