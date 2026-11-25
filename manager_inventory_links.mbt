///|
fn manager_inventory_link_uris(
  owner : Resource,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(owner.json, "Links", key, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Returns the manager's explicit computer system declarations without fetching them.
pub fn ManagerInfo::managed_system_uris(
  self : ManagerInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagerForServers")
}

///|
/// Reads the systems declared by this manager without further navigation.
pub async fn ManagerInfo::managed_systems(
  self : ManagerInfo,
  client : Client,
) -> TypedCollection[SystemInfo] {
  let paths = self.managed_system_uris()
  client.get_objects(paths.value().unwrap_or([]), Resource::system_info)
}

///|
/// Returns managed chassis declarations, not the manager's physical location.
pub fn ManagerInfo::managed_chassis_uris(
  self : ManagerInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagerForChassis")
}

///|
/// Reads only the chassis explicitly declared as managed by this manager.
pub async fn ManagerInfo::managed_chassis(
  self : ManagerInfo,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  let paths = self.managed_chassis_uris()
  client.get_objects(paths.value().unwrap_or([]), Resource::chassis_info)
}

///|
/// Returns the manager's declared physical chassis, not an item it manages.
pub fn ManagerInfo::containing_chassis_uri(
  self : ManagerInfo,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ManagerInChassis", link_uri)
}

///|
/// Reads only the manager's declared physical chassis without following peers.
pub async fn ManagerInfo::containing_chassis(
  self : ManagerInfo,
  client : Client,
) -> Field[ChassisInfo] {
  match self.containing_chassis_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).chassis_info())
  }
}

///|
/// Returns managers physically located in this chassis, not its managing peers.
pub fn ChassisInfo::contained_manager_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagersInChassis")
}

///|
/// Reads only managers explicitly declared as located in this chassis.
pub async fn ChassisInfo::contained_managers(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.contained_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns this system's reported managing peers without reading their resources.
pub fn SystemInfo::managing_manager_uris(
  self : SystemInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only managers in the system's declared ManagedBy array.
pub async fn SystemInfo::managing_managers(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns reported managing peers, independently of physically contained ones.
pub fn ChassisInfo::managing_manager_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only managers in the chassis's declared ManagedBy array.
pub async fn ChassisInfo::managing_managers(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns this facility's own management declarations, not those of its equipment.
pub fn Facility::managing_manager_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only the managing peers declared by this facility.
pub async fn Facility::managing_managers(
  self : Facility,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns the domain's managing peers without borrowing from its facility.
pub fn PowerDomain::managing_manager_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only the managing peers declared by this power domain.
pub async fn PowerDomain::managing_managers(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns managers this manager explicitly describes as managed.
pub fn ManagerInfo::managed_manager_uris(
  self : ManagerInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagerForManagers")
}

///|
/// Reads only the managers in the declared managed array.
pub async fn ManagerInfo::managed_managers(
  self : ManagerInfo,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managed_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns the distinct managers responsible for managing this manager.
pub fn ManagerInfo::managing_manager_uris(
  self : ManagerInfo,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only the declared managing peers without continuing through them.
pub async fn ManagerInfo::managing_managers(
  self : ManagerInfo,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}
