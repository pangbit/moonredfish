///|
/// Storage resource; drives and volumes are read explicitly, never recursively.
pub struct Storage {
  resource : Resource
  status : Field[Health]
}

///|
pub fn Resource::storage(self : Resource) -> Storage raise RedfishError {
  { resource: self, status: read_field(self.json, "Status", parse_health), }
}

///|
/// Reads the Drives@odata.count annotation on this saved Storage resource.
pub fn Storage::drives_count(self : Storage) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "Drives@odata.count", exact_storage_inventory_count)
}

///|
/// Reads the Redundancy@odata.count annotation on this saved Storage resource.
pub fn Storage::redundancy_count(self : Storage) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "Redundancy@odata.count", exact_storage_inventory_count)
}

///|
/// Reads the StorageControllers@odata.count annotation on this saved Storage resource.
pub fn Storage::embedded_controllers_count(self : Storage) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "StorageControllers@odata.count", exact_storage_inventory_count)
}

///|
/// One controller entry embedded in a Storage resource. MemberId is local to that array.
pub struct EmbeddedStorageController {
  member_id : Field[String]
  model : Field[String]
  firmware_version : Field[String]
}

///|
/// Reads the legacy StorageControllers array in place, preserving order and null entries.
pub fn Storage::embedded_controllers(
  self : Storage,
) -> Field[Array[Field[EmbeddedStorageController]]] raise RedfishError {
  read_array(self.resource.json, "StorageControllers", embedded_controller_row)
}

///|
fn embedded_controller_row(
  item : Json,
) -> Field[EmbeddedStorageController] raise RedfishError {
  match item {
    Null => Null
    row => Value({
      member_id: read_field(row, "MemberId", string_value),
      model: read_field(row, "Model", string_value),
      firmware_version: read_field(row, "FirmwareVersion", string_value),
    })
  }
}

///|
/// Reads one zero-based slot in the saved StorageControllers array. An absent
/// array or slot is Missing. An explicit null array or slot is Null.
pub fn Storage::embedded_controller_at(
  self : Storage,
  index : Int,
) -> Field[EmbeddedStorageController] raise RedfishError {
  match read_field(self.resource.json, "StorageControllers", typed_collection_array) {
    Missing => Missing
    Null => Null
    Value(rows) =>
      match rows.get(index) {
        None => Missing
        Some(row) => embedded_controller_row(row)
      }
  }
}

///|
/// Model, firmware and reported health of an individual storage controller.
pub struct StorageController {
  resource : Resource
  model : Field[String]
  firmware_version : Field[String]
  status : Field[Health]
}

///|
pub fn Resource::storage_controller(
  self : Resource,
) -> StorageController raise RedfishError {
  {
    resource: self,
    model: read_field(self.json, "Model", string_value),
    firmware_version: read_field(self.json, "FirmwareVersion", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads Manufacturer from this individual StorageController record.
pub fn StorageController::manufacturer(self : StorageController) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Manufacturer", string_value)
}

///|
/// Reads PartNumber from this individual StorageController record.
pub fn StorageController::part_number(self : StorageController) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PartNumber", string_value)
}

///|
/// Reads SKU from this individual StorageController record.
pub fn StorageController::sku(self : StorageController) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
/// Reads SerialNumber from this individual StorageController record.
pub fn StorageController::serial_number(self : StorageController) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SerialNumber", string_value)
}

///|
/// Reads AssetTag from this individual StorageController record.
pub fn StorageController::asset_tag(self : StorageController) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AssetTag", string_value)
}

///|
/// Reports whether the selected controller is logical.
pub fn StorageController::is_logical(self : StorageController) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "IsLogical", bool_value)
}

///|
/// Maximum supported storage-bus speed between this controller and its devices, in Gbit/s.
pub fn StorageController::speed_gbps(self : StorageController) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "SpeedGbps", number_value)
}

///|
/// PCIe interface reported for the connection from this controller to its host.
pub fn StorageController::pcie_interface(self : StorageController) -> Field[PCIeInterface] raise RedfishError {
  read_field(self.resource.json, "PCIeInterface", parse_pcie_interface)
}

///|
/// Selected physical drive inventory, without conflating it with a volume.
pub struct Drive {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  part_number : Field[String]
  revision : Field[String]
  protocol : Field[String]
  media_type : Field[String]
  capacity_bytes : Field[Double]
  failure_predicted : Field[Bool]
  predicted_media_life_left_percent : Field[Double]
  status : Field[Health]
}

///|
pub fn Resource::drive(self : Resource) -> Drive raise RedfishError {
  {
    resource: self,
    manufacturer: read_field(self.json, "Manufacturer", string_value),
    model: read_field(self.json, "Model", string_value),
    serial_number: read_field(self.json, "SerialNumber", string_value),
    part_number: read_field(self.json, "PartNumber", string_value),
    revision: read_field(self.json, "Revision", string_value),
    protocol: read_field(self.json, "Protocol", string_value),
    media_type: read_field(self.json, "MediaType", string_value),
    capacity_bytes: self.drive_measurements().capacity_bytes(),
    failure_predicted: read_field(self.json, "FailurePredicted", bool_value),
    predicted_media_life_left_percent: model_optional(
      read_field(self.json, "PredictedMediaLifeLeftPercent", number_value),
    ),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Asset tag reported for inventory tracking.
pub fn Drive::asset_tag(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AssetTag", string_value)
}

///|
/// Stock-keeping unit reported for this drive.
pub fn Drive::sku(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
/// Spare part number reported for this drive.
pub fn Drive::spare_part_number(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SparePartNumber", string_value)
}

///|
/// Manufacturer-reported firmware version.
pub fn Drive::firmware_version(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "FirmwareVersion", string_value)
}

///|
/// Vendor-reported hardware version.
pub fn Drive::hardware_version(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "HardwareVersion", string_value)
}

///|
/// Form factor of the drive installed in the slot, as reported on this drive.
pub fn Drive::drive_form_factor(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "DriveFormFactor", string_value)
}

///|
/// Form factor of the slot, as reported on this drive.
pub fn Drive::slot_form_factor(self : Drive) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SlotFormFactor", string_value)
}

///|
/// Drive protocols the slot reports it can support, in declaration order.
pub fn Drive::slot_capable_protocols(
  self : Drive,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "SlotCapableProtocols", nullable_string_value)
}

///|
/// Whether this drive reports accessibility to an initiator over multiple paths.
pub fn Drive::multipath(self : Drive) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Multipath", bool_value)
}

///|
/// Rotation speed reported by the drive, in revolutions per minute.
pub fn Drive::rotation_speed_rpm(self : Drive) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "RotationSpeedRPM", number_value)
}

///|
/// The smallest addressable block reported by the drive, in bytes.
pub fn Drive::block_size_bytes(self : Drive) -> Field[Int64] raise RedfishError {
  self.resource.drive_measurements().block_size_bytes()
}

///|
/// Fastest bus speed the drive reports it can support, in Gbit/s.
pub fn Drive::capable_speed_gbps(
  self : Drive,
) -> Field[Double] raise RedfishError {
  self.resource.drive_measurements().capable_speed_gbps()
}

///|
/// Current bus speed the drive reports for its controller link, in Gbit/s.
pub fn Drive::negotiated_speed_gbps(
  self : Drive,
) -> Field[Double] raise RedfishError {
  self.resource.drive_measurements().negotiated_speed_gbps()
}

///|
/// Selected logical volume inventory. RAIDType and VolumeType remain separate.
pub struct Volume {
  resource : Resource
  capacity_bytes : Field[Double]
  optimum_io_size_bytes : Field[Int64]
  volume_type : Field[String]
  raid_type : Field[String]
  status : Field[Health]
}

///|
pub fn Resource::volume(self : Resource) -> Volume raise RedfishError {
  {
    resource: self,
    capacity_bytes: read_field(self.json, "CapacityBytes", safe_integer_value),
    optimum_io_size_bytes: model_optional(
      read_field(self.json, "OptimumIOSizeBytes", model_integer),
    ),
    volume_type: read_field(self.json, "VolumeType", string_value),
    raid_type: read_field(self.json, "RAIDType", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the display name reported on this volume.
pub fn Volume::display_name(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "DisplayName", string_value)
}

///|
/// Reads the reported manufacturer or implementer of this volume.
pub fn Volume::manufacturer(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Manufacturer", string_value)
}

///|
/// Reads the implementation model reported on this volume.
pub fn Volume::model(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Model", string_value)
}

///|
/// Storage access capabilities advertised by this volume, in declaration order.
pub fn Volume::access_capabilities(
  self : Volume,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "AccessCapabilities", nullable_string_value)
}

///|
/// Whether the volume reports I/O performance mode enabled.
pub fn Volume::io_perf_mode_enabled(self : Volume) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "IOPerfModeEnabled", bool_value)
}

///|
/// Usage type reported by this volume.
pub fn Volume::volume_usage(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "VolumeUsage", string_value)
}

///|
/// Whether this volume reports a boot image capable of booting.
pub fn Volume::is_boot_capable(self : Volume) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "IsBootCapable", bool_value)
}

///|
/// Host-visible LUN reported on the volume in a single-connect configuration.
pub fn Volume::logical_unit_number(self : Volume) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "LogicalUnitNumber", model_integer)
}

///|
/// Reads the volume's reported use of compression.
pub fn Volume::compressed(self : Volume) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Compressed", bool_value)
}

///|
/// Reads the volume's reported use of deduplication.
pub fn Volume::deduplicated(self : Volume) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Deduplicated", bool_value)
}

///|
/// Reads the supported storage allocation policy reported on the volume.
pub fn Volume::provisioning_policy(self : Volume) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ProvisioningPolicy", string_value)
}

///|
/// Interface inventory. MAC addresses and hostname remain private caller data.
pub struct EthernetInterface {
  resource : Resource
  auto_neg : Field[Bool]
  dhcpv4 : Field[DHCPv4Configuration]
  dhcpv6 : Field[DHCPv6Configuration]
  ethernet_interface_type : Field[String]
  ipv6_default_gateway : Field[String]
  ipv6_enabled : Field[Bool]
  name_servers : Field[Array[String]]
  routing_scope : Field[String]
  stateless_address_auto_config : Field[StatelessAddressAutoConfiguration]
  static_name_servers : Field[Array[String]]
  team_mode : Field[String]
  uefi_device_path : Field[String]
  mac_address : Field[String]
  permanent_mac_address : Field[String]
  hostname : Field[String]
  fqdn : Field[String]
  interface_enabled : Field[Bool]
  mtu_size_bytes : Field[Int64]
  speed_mbps : Field[Double]
  full_duplex : Field[Bool]
  link_status : Field[String]
  status : Field[Health]
}

///|
pub fn Resource::ethernet_interface(
  self : Resource,
) -> EthernetInterface raise RedfishError {
  {
    resource: self,
    auto_neg: read_field(self.json, "AutoNeg", bool_value),
    dhcpv4: read_field(self.json, "DHCPv4", parse_dhcpv4_configuration),
    dhcpv6: read_field(self.json, "DHCPv6", parse_dhcpv6_configuration),
    ethernet_interface_type: read_field(
      self.json,
      "EthernetInterfaceType",
      string_value,
    ),
    ipv6_default_gateway: read_field(
      self.json,
      "IPv6DefaultGateway",
      string_value,
    ),
    ipv6_enabled: read_field(self.json, "IPv6Enabled", bool_value),
    name_servers: read_array(self.json, "NameServers", string_value),
    routing_scope: read_field(self.json, "RoutingScope", string_value),
    stateless_address_auto_config: read_field(
      self.json,
      "StatelessAddressAutoConfig",
      parse_stateless_address_auto_configuration,
    ),
    static_name_servers: read_array(
      self.json,
      "StaticNameServers",
      string_value,
    ),
    team_mode: read_field(self.json, "TeamMode", string_value),
    uefi_device_path: read_field(self.json, "UefiDevicePath", string_value),
    mac_address: read_field(self.json, "MACAddress", string_value),
    permanent_mac_address: read_field(
      self.json,
      "PermanentMACAddress",
      string_value,
    ),
    hostname: read_field(self.json, "HostName", string_value),
    fqdn: read_field(self.json, "FQDN", string_value),
    interface_enabled: read_field(self.json, "InterfaceEnabled", bool_value),
    mtu_size_bytes: read_field(self.json, "MTUSize", model_integer),
    speed_mbps: read_field(self.json, "SpeedMbps", safe_integer_value),
    full_duplex: read_field(self.json, "FullDuplex", bool_value),
    link_status: read_field(self.json, "LinkStatus", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Physical network adapter inventory, separate from EthernetInterface.
pub struct NetworkAdapter {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  part_number : Field[String]
  status : Field[Health]
}

///|
pub fn Resource::network_adapter(
  self : Resource,
) -> NetworkAdapter raise RedfishError {
  {
    resource: self,
    manufacturer: read_field(self.json, "Manufacturer", string_value),
    model: read_field(self.json, "Model", string_value),
    serial_number: read_field(self.json, "SerialNumber", string_value),
    part_number: read_field(self.json, "PartNumber", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the SKU reported on this saved adapter.
pub fn NetworkAdapter::sku(self : NetworkAdapter) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
/// Reads the adapter-wide LLDP enable flag reported in the saved record.
pub fn NetworkAdapter::lldp_enabled(self : NetworkAdapter) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LLDPEnabled", bool_value)
}

///|
/// Selected read-only link status and current speed for a Redfish Port resource.
pub struct Port {
  resource : Resource
  link_status : Field[String]
  current_speed_gbps : Field[Double]
}

///|
pub fn Resource::port(self : Resource) -> Port raise RedfishError {
  {
    resource: self,
    link_status: read_field(self.json, "LinkStatus", string_value),
    current_speed_gbps: read_field(self.json, "CurrentSpeedGbps", number_value),
  }
}

///|
/// Reads this port's reported maximum frame size in bytes.
pub fn Port::max_frame_size_bytes(
  self : Port,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "MaxFrameSize", model_integer)
}

///|
/// Reads the number of physical transport links contained in this port.
pub fn Port::width(self : Port) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "Width", model_integer)
}

///|
/// Reads the port's reported maximum unidirectional speed in Gbit/s, including protocol overhead.
pub fn Port::max_speed_gbps(self : Port) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "MaxSpeedGbps", number_value)
}

///|
/// Reads whether this port reports a signal appropriate for its link technology.
pub fn Port::signal_detected(self : Port) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "SignalDetected", bool_value)
}

///|
/// Reads the hardware-defined identifier reported by this port.
pub fn Port::port_id(self : Port) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PortId", string_value)
}

///|
/// Reads the physical connection medium reported by this port.
pub fn Port::port_medium(self : Port) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PortMedium", string_value)
}

///|
/// Reads the protocol reported by this port.
pub fn Port::port_protocol(self : Port) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PortProtocol", string_value)
}

///|
/// Reads the connection type reported in this port's FibreChannel object.
pub fn Port::fibre_channel_connection_type(self : Port) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "FibreChannel", "PortConnectionType", string_value)
}

///|
/// Reads the desired administrative state declared by this port.
pub fn Port::link_state(self : Port) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "LinkState", string_value)
}

///|
/// Reads the current network technology reported at the top level of this port.
pub fn Port::link_network_technology(
  self : Port,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "LinkNetworkTechnology", string_value)
}

///|
/// Reads the saved port's IEEE 802.3az Energy-Efficient Ethernet enable flag.
pub fn Port::eee_enabled(self : Port) -> Field[Bool] raise RedfishError {
  nested_field(self.resource.json, "Ethernet", "EEEEnabled", bool_value)
}

///|
/// Reads the port's LLDP setting. An adapter-level disable takes precedence.
pub fn Port::lldp_enabled(self : Port) -> Field[Bool] raise RedfishError {
  nested_field(self.resource.json, "Ethernet", "LLDPEnabled", bool_value)
}

///|
/// Reads this port's locally configured IEEE 802.3x flow control setting.
pub fn Port::flow_control_configuration(self : Port) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Ethernet", "FlowControlConfiguration", string_value)
}

///|
/// Reads the IEEE 802.3x behavior this port reports negotiating with its link partner.
pub fn Port::flow_control_status(self : Port) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Ethernet", "FlowControlStatus", string_value)
}

///|
/// Reads this port's own operating state, health and health rollup.
pub fn Port::status(self : Port) -> Field[Health] raise RedfishError {
  read_field(self.resource.json, "Status", parse_health)
}

///|
/// Read-only log service metadata. No clear-log or log-control API exists.
pub struct LogService {
  resource : Resource
  date_time : Field[String]
  service_enabled : Field[Bool]
  max_number_of_records : Field[Double]
  over_write_policy : Field[String]
  status : Field[Health]
}

///|
pub fn Resource::log_service(self : Resource) -> LogService raise RedfishError {
  {
    resource: self,
    date_time: read_field(self.json, "DateTime", string_value),
    service_enabled: read_field(self.json, "ServiceEnabled", bool_value),
    max_number_of_records: read_field(
      self.json,
      "MaxNumberOfRecords",
      safe_integer_value,
    ),
    over_write_policy: read_field(self.json, "OverWritePolicy", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Log text and message arguments can contain private data. Never print by default.
pub struct LogEntry {
  resource : Resource
  entry_type : Field[String]
  severity : Field[String]
  created : Field[String]
  message : Field[String]
  message_id : Field[String]
  message_args : Field[Array[String]]
}

///|
/// Source metadata declared by a historical log entry.
pub struct LogEntryOrigin {
  uri : Field[String]
  unavailable : Field[Bool]
}

///|
/// Reads the declared source and availability flag locally, without resolving the URI.
pub fn LogEntry::origin_of_condition(
  self : LogEntry,
) -> LogEntryOrigin raise RedfishError {
  {
    uri: nested_field(
      self.resource.json,
      "Links",
      "OriginOfCondition",
      link_uri,
    ),
    unavailable: read_field(
      self.resource.json,
      "OriginOfConditionUnavailable",
      bool_value,
    ),
  }
}

///|
/// Reads related entry URIs in declaration order from this entry's Links object.
pub fn LogEntry::related_log_entry_links(
  self : LogEntry,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "RelatedLogEntries", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the entry code reported by a System Event Log record.
pub fn LogEntry::entry_code(self : LogEntry) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EntryCode", string_value)
}

///|
/// Reads the legacy EventType property from the saved log entry.
pub fn LogEntry::event_type(self : LogEntry) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EventType", string_value)
}

///|
/// Reads the event identifier exactly as reported by the log entry.
pub fn LogEntry::event_id(self : LogEntry) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EventId", string_value)
}

///|
/// Reads the reported event group, including group zero.
pub fn LogEntry::event_group_id(
  self : LogEntry,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "EventGroupId", model_integer)
}

///|
/// Reads the reported occurrence time verbatim, including its offset and precision.
pub fn LogEntry::event_timestamp(
  self : LogEntry,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "EventTimestamp", string_value)
}

///|
/// Reads the resolution text supplied by the log entry.
pub fn LogEntry::resolution(
  self : LogEntry,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Resolution", string_value)
}

///|
/// Reads the reported resolution flag. DMTF recommends ignoring it for OK severity.
pub fn LogEntry::resolved(self : LogEntry) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Resolved", bool_value)
}

///|
/// Reads the SEL record's GeneratorId with its original hex spelling.
pub fn LogEntry::generator_id(
  self : LogEntry,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "GeneratorId", string_value)
}

///|
/// Reads the sensor number reported by an IPMI System Event Log entry.
pub fn LogEntry::sensor_number(
  self : LogEntry,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "SensorNumber", model_integer)
}

///|
/// Reads the sensor type as spelled in the entry.
pub fn LogEntry::sensor_type(self : LogEntry) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SensorType", string_value)
}

///|
pub fn Resource::log_entry(self : Resource) -> LogEntry raise RedfishError {
  {
    resource: self,
    entry_type: read_field(self.json, "EntryType", string_value),
    severity: read_field(self.json, "Severity", string_value),
    created: read_field(self.json, "Created", string_value),
    message: read_field(self.json, "Message", string_value),
    message_id: read_field(self.json, "MessageId", string_value),
    message_args: read_array(self.json, "MessageArgs", string_value),
  }
}

///|
/// Version and status reported for a firmware or software component.
pub struct SoftwareInventory {
  resource : Resource
  version : Field[String]
  software_id : Field[String]
  manufacturer : Field[String]
  lowest_supported_version : Field[String]
  updateable : Field[Bool]
  status : Field[Health]
}

///|
/// Reads the image size in bytes from the saved integer representation.
pub fn SoftwareInventory::size_bytes(
  self : SoftwareInventory,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "SizeBytes", value => {
    if value is Number(n, repr=None) && n.abs() >= 9007199254740992.0 {
      raise InvalidResponse(
        "large firmware size requires the original JSON integer",
      )
    }
    model_integer(value)
  })
}

///|
/// Whether the service reports this image as write-protected.
pub fn SoftwareInventory::write_protected(
  self : SoftwareInventory,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "WriteProtected", bool_value)
}

///|
/// Whether the service reports a reset requirement when updating this image.
pub fn SoftwareInventory::reset_required_on_update(
  self : SoftwareInventory,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ResetRequiredOnUpdate", bool_value)
}

///|
/// Whether the service reports this image in use on one or more devices.
pub fn SoftwareInventory::active(
  self : SoftwareInventory,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Active", bool_value)
}

///|
/// Whether the service reports this image ready for activation.
pub fn SoftwareInventory::staged(
  self : SoftwareInventory,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Staged", bool_value)
}

///|
/// The release or production date exactly as reported by this inventory entry.
pub fn SoftwareInventory::release_date(
  self : SoftwareInventory,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ReleaseDate", string_value)
}

///|
/// The release classification exactly as reported by this inventory entry.
pub fn SoftwareInventory::release_type(
  self : SoftwareInventory,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ReleaseType", string_value)
}

///|
/// The reported format of Version, preserving the scheme string verbatim.
pub fn SoftwareInventory::version_scheme(
  self : SoftwareInventory,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "VersionScheme", string_value)
}

///|
fn software_target_uris(
  image : SoftwareInventory,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(image.resource.json, "Links", key, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Devices on which this saved image reports it is running, in declaration order.
pub fn SoftwareInventory::active_target_uris(
  self : SoftwareInventory,
) -> Field[Array[String]] raise RedfishError {
  software_target_uris(self, "ActiveTargets")
}

///|
/// Devices on which this saved image reports it is staged, in declaration order.
pub fn SoftwareInventory::staged_target_uris(
  self : SoftwareInventory,
) -> Field[Array[String]] raise RedfishError {
  software_target_uris(self, "StagedTargets")
}

///|
/// Returns the origin-relative resource URIs declared in RelatedItem, without fetching them.
pub fn SoftwareInventory::related_item_links(
  self : SoftwareInventory,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "RelatedItem", link_uri)
}

///|
/// Reads each declared RelatedItem as a generic resource, retaining failures by URI.
pub async fn SoftwareInventory::related_item(
  self : SoftwareInventory,
  client : Client,
) -> TypedCollection[Resource] {
  let paths = self.related_item_links().value().unwrap_or([])
  client.get_objects(paths, resource => resource)
}

///|
pub fn Resource::software_inventory(
  self : Resource,
) -> SoftwareInventory raise RedfishError {
  {
    resource: self,
    version: read_field(self.json, "Version", string_value),
    software_id: read_field(self.json, "SoftwareId", string_value),
    manufacturer: read_field(self.json, "Manufacturer", string_value),
    lowest_supported_version: read_field(
      self.json,
      "LowestSupportedVersion",
      string_value,
    ),
    updateable: read_field(self.json, "Updateable", bool_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Current BIOS attributes retained as an object; no settings write or action.
pub struct Bios {
  resource : Resource
  attribute_registry : Field[String]
  attributes : Field[Json]
}

///|
pub fn Resource::bios(self : Resource) -> Bios raise RedfishError {
  {
    resource: self,
    attribute_registry: read_field(self.json, "AttributeRegistry", string_value),
    attributes: read_field(self.json, "Attributes", object_value),
  }
}
