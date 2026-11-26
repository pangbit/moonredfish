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

///|
/// Technology and speed autonegotiation reports from one LinkConfiguration row.
pub struct PortAutoSpeedNegotiation {
  link_network_technology : Field[String]
  auto_speed_negotiation_capable : Field[Bool]
  auto_speed_negotiation_enabled : Field[Bool]
}

///|
/// Reads both flags at their original row positions in the saved port.
pub fn Port::auto_speed_negotiation(
  self : Port,
) -> Field[Array[Field[PortAutoSpeedNegotiation]]] raise RedfishError {
  read_nullable_items(self.resource.json, "LinkConfiguration", row => {
    link_network_technology: read_field(row, "LinkNetworkTechnology", string_value),
    auto_speed_negotiation_capable: read_field(row, "AutoSpeedNegotiationCapable", bool_value),
    auto_speed_negotiation_enabled: read_field(row, "AutoSpeedNegotiationEnabled", bool_value),
  })
}

///|
/// A reported autonegotiation pair. The per-lane speed includes protocol overhead.
pub struct ConfiguredNetworkLink {
  speed_gbps_per_lane : Field[Double]
  configured_width : Field[Int64]
}

///|
/// The configured pairs belonging to one saved LinkConfiguration row.
pub struct PortLinkRestrictions {
  link_network_technology : Field[String]
  configured_network_links : Field[Array[Field[ConfiguredNetworkLink]]]
}

///|
/// Reads each row's configured pairs in archive order.
pub fn Port::configured_network_links(
  self : Port,
) -> Field[Array[Field[PortLinkRestrictions]]] raise RedfishError {
  read_nullable_items(self.resource.json, "LinkConfiguration", row => {
    link_network_technology: read_field(row, "LinkNetworkTechnology", string_value),
    configured_network_links: read_nullable_items(row, "ConfiguredNetworkLinks", pair => {
      speed_gbps_per_lane: read_field(pair, "ConfiguredLinkSpeedGbps", number_value),
      configured_width: read_field(pair, "ConfiguredWidth", model_integer),
    }),
  })
}
