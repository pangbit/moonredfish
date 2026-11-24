///|
/// One device in a SimpleStorage resource. CapacityBytes maps *uint on 64-bit hosts.
pub struct Device {
  json : Json
  capacity_bytes : Field[UInt64]
  manufacturer : Field[String]
  model : Field[String]
  name : Field[String]
  oem : Field[Json]
  status : Health
}

///|
fn model_health(json : Json) -> Health raise RedfishError {
  let status = model_object(json, "Status")
  {
    json: status,
    state: model_string(status, "State"),
    health: model_string(status, "Health"),
    health_rollup: model_string(status, "HealthRollup"),
  }
}

///|
fn parse_simple_storage_device(value : Json) -> Device raise RedfishError {
  let value : Json = if value is Null { {} } else { value }
  require_object(value)
  {
    json: value,
    capacity_bytes: model_optional(
      read_field(value, "CapacityBytes", model_unsigned),
    ),
    manufacturer: model_string(value, "Manufacturer"),
    model: model_string(value, "Model"),
    name: model_string(value, "Name"),
    oem: read_field(value, "Oem", item => item),
    status: model_health(value),
  }
}

///|
/// SimpleStorage devices and links remain separate from the modern Storage model.
pub struct SimpleStorage {
  resource : Resource
  devices : Field[Array[Device]]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  status : Health
  uefi_device_path : Field[String]
  priv chassis_path : String
  priv storage_path : String
}

///|
/// Decodes SimpleStorage metadata without changing devices or following links implicitly.
///
/// ```mbt check
/// test {
///   let simple = @moonredfish.parse_resource(
///     "/redfish/v1/Systems/1/SimpleStorage/1",
///     {
///       "Devices": [{ "Name": "Synthetic", "CapacityBytes": 1024 }],
///       "UefiDevicePath": "PciRoot(0x0)/Pci(0x1,0x0)",
///     },
///   ).simple_storage()
///   guard simple.devices is Value(devices) else { fail("expected device") }
///   assert_eq(devices[0].capacity_bytes.value(), Some(1024UL))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_simple_storage(uri))
///     ignore(client.list_referenced_simple_storages(uri).failures)
///     ignore(simple.chassis(client))
///     ignore(simple.storage(client))
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::simple_storage(
  self : Resource,
) -> SimpleStorage raise RedfishError {
  let links = model_object(self.json, "Links")
  let chassis_path = match links {
    { "Chassis": value, .. } => collection_link(value)
    _ => ""
  }
  let storage_path = match links {
    { "Storage": value, .. } => collection_link(value)
    _ => ""
  }
  let devices = match
    read_array(self.json, "Devices", parse_simple_storage_device) {
    Missing | Null => Null
    Value(items) => Value(items)
  }
  {
    resource: self,
    devices,
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    status: model_health(self.json),
    uefi_device_path: model_string(self.json, "UefiDevicePath"),
    chassis_path,
    storage_path,
  }
}

///|
/// Reads one SimpleStorage with existing byte, operation, path and transport limits.
pub async fn Client::get_simple_storage(
  self : Client,
  path : String,
) -> SimpleStorage {
  self.read_service_resource(path).simple_storage()
}

///|
/// Reads SimpleStorage collections through the shared partial-result reader.
pub async fn Client::list_referenced_simple_storages(
  self : Client,
  path : String,
) -> TypedCollection[SimpleStorage] {
  self.read_typed_collection(path, Resource::simple_storage)
}

///|
/// Reads only Links.Chassis, returning Null without a request for an empty link.
pub async fn SimpleStorage::chassis(
  self : SimpleStorage,
  client : Client,
) -> Field[ChassisInfo] {
  if self.chassis_path == "" {
    Null
  } else {
    Value(client.read_service_resource(self.chassis_path).chassis_info())
  }
}

///|
/// Reads only Links.Storage, returning Null without a request for an empty link.
pub async fn SimpleStorage::storage(
  self : SimpleStorage,
  client : Client,
) -> Field[Storage] {
  if self.storage_path == "" {
    Null
  } else {
    Value(client.read_service_resource(self.storage_path).storage())
  }
}
