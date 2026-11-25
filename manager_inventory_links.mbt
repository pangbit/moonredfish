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
