///|
/// Selected reported part identity and condition. binary_data_uri is metadata only.
pub struct AssemblyMember {
  json : Json
  member_id : Field[String]
  model : Field[String]
  part_number : Field[String]
  sku : Field[String]
  serial_number : Field[String]
  spare_part_number : Field[String]
  producer : Field[String]
  vendor : Field[String]
  version : Field[String]
  engineering_change_level : Field[String]
  country_code_of_origin : Field[String]
  production_date : Field[String]
  physical_context : Field[String]
  binary_data_uri : Field[String]
  replaceable : Field[Bool]
  ready_to_remove : Field[Bool]
  status : Field[Health]
}

///|
/// One Redfish Assembly resource with ordered embedded part records.
pub struct Assembly {
  resource : Resource
  members : Field[Array[AssemblyMember]]
  reported_count : Field[Int32]
}

///|
fn parse_assembly_member(json : Json) -> AssemblyMember raise RedfishError {
  {
    json,
    member_id: read_field(json, "MemberId", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    sku: read_field(json, "SKU", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    producer: read_field(json, "Producer", string_value),
    vendor: read_field(json, "Vendor", string_value),
    version: read_field(json, "Version", string_value),
    engineering_change_level: read_field(
      json, "EngineeringChangeLevel", string_value,
    ),
    country_code_of_origin: read_field(
      json, "ISOCountryCodeOfOrigin", string_value,
    ),
    production_date: read_field(json, "ProductionDate", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    binary_data_uri: read_field(json, "BinaryDataURI", string_value),
    replaceable: read_field(json, "Replaceable", bool_value),
    ready_to_remove: read_field(json, "ReadyToRemove", bool_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Decodes part inventory locally without following binary data URIs.
pub fn Resource::assembly(self : Resource) -> Assembly raise RedfishError {
  {
    resource: self,
    members: read_array(self.json, "Assemblies", parse_assembly_member),
    reported_count: read_field(self.json, "Assemblies@odata.count", count_value),
  }
}

///|
/// Reads an Assembly resource at its known URI.
pub async fn Client::get_assembly(self : Client, path : String) -> Assembly {
  self.get(path).assembly()
}

///|
/// Reads only the Assembly resource explicitly advertised by this chassis.
pub async fn ChassisInfo::assembly(
  self : ChassisInfo,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this processor.
pub async fn Processor::assembly(
  self : Processor,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this memory module.
pub async fn Memory::assembly(
  self : Memory,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this drive.
pub async fn Drive::assembly(self : Drive, client : Client) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this storage controller.
pub async fn StorageController::assembly(
  self : StorageController,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this battery.
pub async fn Battery::assembly(
  self : Battery,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads a modern fan's declared assembly catalog, not a legacy embedded fan.
pub async fn Fan::assembly(self : Fan, client : Client) -> Field[Assembly] {
  match self.resource {
    None => Missing
    Some(resource) =>
      client.linked_inventory_singleton(
        resource,
        "Assembly",
        Resource::assembly,
      )
  }
}

///|
/// Reads a modern power supply's declared assembly catalog.
pub async fn PowerSupply::assembly(
  self : PowerSupply,
  client : Client,
) -> Field[Assembly] {
  match self.resource {
    None => Missing
    Some(resource) =>
      client.linked_inventory_singleton(
        resource,
        "Assembly",
        Resource::assembly,
      )
  }
}

///|
/// Reads the assembly catalog explicitly declared by this PCIe device.
pub async fn PCIeDevice::assembly(
  self : PCIeDevice,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}

///|
/// Reads the assembly catalog explicitly declared by this physical network adapter.
pub async fn NetworkAdapter::assembly(
  self : NetworkAdapter,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(
    self.resource,
    "Assembly",
    Resource::assembly,
  )
}
