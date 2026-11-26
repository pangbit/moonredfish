///|
/// Follows ComputerSystem.Storage within one bounded collection operation.
pub async fn Client::storage(
  self : Client,
  owner : Resource,
) -> Field[Array[Storage]] {
  match self.linked_members(owner, "Storage") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::storage))
  }
}

///|
/// Lists readable storage subsystems in service order, with failures keyed by URI.
pub async fn SystemInfo::storage(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[Storage] {
  let path = self.resource.link("Storage").unwrap_or("")
  client.get_collection_objects(path, Resource::storage)
}

///|
/// Reads Links.Drives@odata.count from this chassis without opening any drive links.
pub fn ChassisInfo::linked_drives_count(
  self : ChassisInfo,
) -> Field[Int64] raise RedfishError {
  nested_field(self.resource.json, "Links", "Drives@odata.count", value => {
    if value is Number(_, repr=None) {
      return safe_integer_value(value).to_int64()
    }
    storage_inventory_count(value)
  })
}

///|
/// Follows the declared chassis drive collection, or legacy Links.Drives when
/// the collection URI is empty. Successful drives retain declaration order.
pub async fn ChassisInfo::drives(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[Drive] {
  if self.resource.json is { "Drives": link, .. } {
    let path = collection_link(link)
    if path != "" {
      return client.get_collection_objects(path, Resource::drive)
    }
  }
  match nested_field(self.resource.json, "Links", "Drives", typed_collection_array) {
    Value(members) if !members.is_empty() =>
      client.get_objects(members.map(collection_link), Resource::drive)
    _ => { items: Value([]), failures: Map([]), }
  }
}

///|
/// Follows Storage.Volumes within one bounded collection operation.
pub async fn Client::volumes(
  self : Client,
  owner : Resource,
) -> Field[Array[Volume]] {
  match self.linked_members(owner, "Volumes") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::volume))
  }
}

///|
/// Lists the controllers declared by the storage subsystem, including those
/// with no associated volumes. Member failures are keyed by their URI.
pub async fn Storage::controllers(
  self : Storage,
  client : Client,
) -> TypedCollection[StorageController] {
  let path = match self.resource.json {
    { "Controllers": value, .. } => collection_link(value)
    _ => ""
  }
  client.get_collection_objects(path, Resource::storage_controller)
}

///|
/// Reads the advertised Storage.Volumes collection with the shared typed reader.
/// Successful volumes and per-URI failures can coexist. Missing or empty links
/// return Null items without a request.
pub async fn Storage::volumes(
  self : Storage,
  client : Client,
) -> TypedCollection[Volume] {
  let path = match self.resource.json {
    { "Volumes": value, .. } => collection_link(value)
    _ => ""
  }
  client.read_typed_collection(path, Resource::volume)
}

///|
fn storage_link_paths(
  owner : Resource,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(owner.json, "Links", key, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Follows Drive.Links.Volumes with the strict link-array reader.
pub async fn Client::drive_volumes(
  self : Client,
  drive : Resource,
) -> Field[Array[Volume]] {
  self.read_link_array(storage_link_paths(drive, "Volumes"), Resource::volume)
}

///|
/// Reads the drive's advertised volumes in link order, with failures keyed by URI.
pub async fn Drive::volumes(
  self : Drive,
  client : Client,
) -> TypedCollection[Volume] {
  let paths = storage_link_paths(self.resource, "Volumes")
  client.get_objects(paths.value().unwrap_or([]), Resource::volume)
}

///|
/// Reads the volume's current member drives with the strict link-array reader.
pub async fn Client::volume_drives(
  self : Client,
  volume : Resource,
) -> Field[Array[Drive]] {
  self.read_link_array(storage_link_paths(volume, "Drives"), Resource::drive)
}

///|
/// Reads the dedicated spares assigned to this volume, stopping on the first error.
pub async fn Client::volume_dedicated_spare_drives(
  self : Client,
  volume : Resource,
) -> Field[Array[Drive]] {
  self.read_link_array(
    storage_link_paths(volume, "DedicatedSpareDrives"),
    Resource::drive,
  )
}

///|
/// Returns readable member drives in advertised order and failures keyed by URI.
pub async fn Volume::drives(
  self : Volume,
  client : Client,
) -> TypedCollection[Drive] {
  let paths = storage_link_paths(self.resource, "Drives")
  client.get_objects(paths.value().unwrap_or([]), Resource::drive)
}

///|
/// Returns readable dedicated spares in advertised order and failures keyed by URI.
pub async fn Volume::dedicated_spare_drives(
  self : Volume,
  client : Client,
) -> TypedCollection[Drive] {
  let paths = storage_link_paths(self.resource, "DedicatedSpareDrives")
  client.get_objects(paths.value().unwrap_or([]), Resource::drive)
}

///|
/// Reads the volume's declared controllers, stopping on the first failure.
pub async fn Client::volume_controllers(
  self : Client,
  volume : Resource,
) -> Field[Array[StorageController]] {
  self.read_link_array(
    storage_link_paths(volume, "Controllers"),
    Resource::storage_controller,
  )
}

///|
/// Returns readable controllers in link order with failures keyed by their URI.
pub async fn Volume::controllers(
  self : Volume,
  client : Client,
) -> TypedCollection[StorageController] {
  let paths = storage_link_paths(self.resource, "Controllers")
  client.get_objects(paths.value().unwrap_or([]), Resource::storage_controller)
}

///|
/// Follows ComputerSystem or Manager.EthernetInterfaces within one bounded collection operation.
pub async fn Client::ethernet_interfaces(
  self : Client,
  owner : Resource,
) -> Field[Array[EthernetInterface]] {
  match self.linked_members(owner, "EthernetInterfaces") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::ethernet_interface))
  }
}

///|
/// Returns the validated EthernetInterface URIs advertised by this Port, in link order.
/// Missing, null and empty arrays remain distinct.
pub fn Port::ethernet_interface_links(
  self : Port,
) -> Field[Array[String]] raise RedfishError {
  match read_field(self.resource.json, "Links", object_value) {
    Missing => Missing
    Null => Null
    Value(links) => read_array(links, "EthernetInterfaces", link_uri)
  }
}

///|
/// Follows Chassis.NetworkAdapters within one bounded collection operation.
pub async fn Client::network_adapters(
  self : Client,
  owner : Resource,
) -> Field[Array[NetworkAdapter]] {
  match self.linked_members(owner, "NetworkAdapters") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::network_adapter))
  }
}

///|
/// Returns readable adapters in service order and failures keyed by URI.
pub async fn ChassisInfo::network_adapters(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[NetworkAdapter] {
  let path = self.resource.link("NetworkAdapters").unwrap_or("")
  client.get_collection_objects(path, Resource::network_adapter)
}

///|
/// Reads the Port collection advertised by this adapter, keeping per-URI failures.
pub async fn NetworkAdapter::ports(
  self : NetworkAdapter,
  client : Client,
) -> TypedCollection[Port] {
  let path = self.resource.link("Ports").unwrap_or("")
  client.get_collection_objects(path, Resource::port)
}

///|
/// Reads the offload processors in this adapter's declared Processors collection.
pub async fn NetworkAdapter::processors(
  self : NetworkAdapter,
  client : Client,
) -> TypedCollection[Processor] {
  let path = self.resource.link("Processors").unwrap_or("")
  client.get_collection_objects(path, Resource::processor)
}

///|
/// Follows ComputerSystem, Chassis or Manager.LogServices within one bounded collection operation.
pub async fn Client::log_services(
  self : Client,
  owner : Resource,
) -> Field[Array[LogService]] {
  match self.linked_members(owner, "LogServices") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::log_service))
  }
}

///|
/// Lists the owner's advertised log services in collection order, with failures by URI.
pub async fn Client::list_log_services(
  self : Client,
  owner : Resource,
) -> TypedCollection[LogService] {
  let path = owner.link("LogServices").unwrap_or("")
  self.get_collection_objects(path, Resource::log_service)
}

///|
/// Follows LogService.Entries within one bounded collection operation.
pub async fn Client::log_entries(
  self : Client,
  owner : Resource,
) -> Field[Array[LogEntry]] {
  match self.linked_members(owner, "Entries") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::log_entry))
  }
}

///|
/// Lists readable entries across the pages advertised by this service.
/// A failed member is recorded under its URI.
pub async fn LogService::entries(
  self : LogService,
  client : Client,
) -> TypedCollection[LogEntry] {
  let path = self.resource.link("Entries").unwrap_or("")
  client.get_collection_objects(path, Resource::log_entry)
}

///|
/// Follows UpdateService.FirmwareInventory within one bounded collection operation.
pub async fn Client::firmware_inventory(
  self : Client,
  owner : Resource,
) -> Field[Array[SoftwareInventory]] {
  match self.linked_members(owner, "FirmwareInventory") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::software_inventory))
  }
}

///|
/// Lists readable members of the advertised firmware collection, with per-URI failures.
pub async fn Client::list_firmware_inventory(
  self : Client,
  update : Resource,
) -> TypedCollection[SoftwareInventory] {
  let path = update.link("FirmwareInventory").unwrap_or("")
  self.get_collection_objects(path, Resource::software_inventory)
}

///|
/// Lists readable members of the advertised software collection, with per-URI failures.
pub async fn Client::list_software_inventory(
  self : Client,
  update : Resource,
) -> TypedCollection[SoftwareInventory] {
  let path = update.link("SoftwareInventory").unwrap_or("")
  self.get_collection_objects(path, Resource::software_inventory)
}

///|
/// Follows ServiceRoot.UpdateService. Its inventory collections are read separately.
pub async fn Client::update_service(
  self : Client,
  root : Resource,
) -> Field[Resource] {
  self.linked_resource(root, "UpdateService")
}

///|
/// Reads current ComputerSystem.Bios only. Does not follow SettingsObject or actions.
pub async fn Client::bios(self : Client, system : Resource) -> Field[Bios] {
  match self.linked_resource(system, "Bios") {
    Missing => Missing
    Null => Null
    Value(resource) => Value(resource.bios())
  }
}

///|
/// Follows Storage.Drives, an array of links rather than a collection.
/// Validates and deduplicates all links before GETs; shares byte/time/member limits.
pub async fn Client::drives(
  self : Client,
  storage : Resource,
) -> Field[Array[Drive]] {
  self.read_link_array(
    read_array(storage.json, "Drives", link_uri),
    Resource::drive,
  )
}

///|
/// Reads the subsystem's declared drives in order and reports member failures by URI.
pub async fn Storage::drives(
  self : Storage,
  client : Client,
) -> TypedCollection[Drive] {
  let paths = read_array(self.resource.json, "Drives", link_uri)
  client.get_objects(paths.value().unwrap_or([]), Resource::drive)
}
