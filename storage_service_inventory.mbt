///|
/// The reported Swordfish storage service summary, separate from System.Storage.
pub struct StorageService {
  resource : Resource
  status : Field[Health]
  drives_uri : Field[String]
  storage_pools_uri : Field[String]
  volumes_uri : Field[String]
}

///|
/// Decodes service metadata without visiting managed devices, pools or volumes.
pub fn Resource::storage_service(self : Resource) -> StorageService raise RedfishError {
  let json = self.json
  {
    resource: self,
    status: read_field(json, "Status", parse_health),
    drives_uri: read_field(json, "Drives", link_uri),
    storage_pools_uri: read_field(json, "StoragePools", link_uri),
    volumes_uri: read_field(json, "Volumes", link_uri),
  }
}

///|
/// Reads the single durable identifier declared by this storage service.
pub fn StorageService::identifier(
  self : StorageService,
) -> Field[VolumeIdentifier] raise RedfishError {
  read_field(self.resource.json, "Identifier", decode_durable_identifier)
}

///|
/// Reads the collection URIs declared in LinesOfService in their saved order.
pub fn StorageService::line_of_service_collection_uris(
  self : StorageService,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "LinesOfService", link_uri)
}

///|
/// Reads this service's reported LinesOfService@odata.count.
pub fn StorageService::lines_of_service_count(
  self : StorageService,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "LinesOfService@odata.count", exact_storage_inventory_count)
}

///|
/// Reads this service's reported StorageSubsystems@odata.count.
pub fn StorageService::storage_subsystems_count(
  self : StorageService,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "StorageSubsystems@odata.count", exact_storage_inventory_count)
}

///|
/// Reads this service's reported SpareResourceSets@odata.count.
pub fn StorageService::spare_resource_sets_count(
  self : StorageService,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "SpareResourceSets@odata.count", exact_storage_inventory_count)
}

///|
/// Reads this service's reported Redundancy@odata.count.
pub fn StorageService::redundancy_count(
  self : StorageService,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "Redundancy@odata.count", exact_storage_inventory_count)
}

///|
/// Reads the storage service summary at an already-known URI.
pub async fn Client::get_storage_service(
  self : Client,
  path : String,
) -> StorageService {
  self.get(path).storage_service()
}

///|
/// Returns the resource URI the service declares in Links.HostingSystem.
pub fn StorageService::hosting_system_uri(
  self : StorageService,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "HostingSystem", value => {
    collection_link(value)
  })
}

///|
/// Reads the declared host once, preserving its reported resource type.
pub async fn StorageService::hosting_system(
  self : StorageService,
  client : Client,
) -> Field[Resource] {
  match self.hosting_system_uri() {
    Missing => Missing
    Null | Value("") => Null
    Value(uri) => Value(client.get(uri))
  }
}

///|
/// Lists only services declared by the root's StorageServices collection.
pub async fn Client::list_storage_services(
  self : Client,
  root : Resource,
) -> TypedCollection[StorageService] {
  let path = read_field(root.json, "StorageServices", link_uri).value().unwrap_or("")
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(path, Resource::storage_service)
}

///|
async fn[T] StorageService::read_declared_collection(
  self : StorageService,
  client : Client,
  key : String,
  decode : (Resource) -> T raise RedfishError,
) -> TypedCollection[T] {
  let link = read_field(self.resource.json, key, value => collection_link(value))
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(link.value().unwrap_or(""), decode)
}

///|
/// A group's identity and the role reported on the group itself.
pub struct EndpointGroup {
  resource : Resource
  group_type : Field[String]
}

///|
/// Decodes the summary without visiting member endpoints or connections.
pub fn Resource::endpoint_group(
  self : Resource,
) -> EndpointGroup raise RedfishError {
  {
    resource: self,
    group_type: read_field(self.json, "GroupType", string_value),
  }
}

///|
/// Lists endpoint groups advertised by this storage service's EndpointGroups link.
pub async fn StorageService::endpoint_groups(
  self : StorageService,
  client : Client,
) -> TypedCollection[EndpointGroup] {
  self.read_declared_collection(client, "EndpointGroups", Resource::endpoint_group)
}

///|
/// Lists endpoints in the service's declared Endpoints collection.
pub async fn StorageService::endpoints(
  self : StorageService,
  client : Client,
) -> TypedCollection[Endpoint] {
  self.read_declared_collection(client, "Endpoints", Resource::endpoint)
}

///|
/// Reads the consistency groups in the service's declared collection.
pub async fn StorageService::consistency_groups(
  self : StorageService,
  client : Client,
) -> TypedCollection[ConsistencyGroup] {
  self.read_declared_collection(
    client,
    "ConsistencyGroups",
    Resource::consistency_group,
  )
}

///|
/// Reads the service's legacy StorageGroups collection independently of Connections.
pub async fn StorageService::storage_groups(
  self : StorageService,
  client : Client,
) -> TypedCollection[StorageGroup] {
  self.read_declared_collection(client, "StorageGroups", Resource::storage_group)
}

///|
/// Lists physical drives explicitly advertised by this storage service.
pub async fn StorageService::drives(
  self : StorageService,
  client : Client,
) -> TypedCollection[Drive] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.drives_uri.value().unwrap_or(""),
    Resource::drive,
  )
}

///|
/// Lists logical volumes explicitly advertised by this storage service.
pub async fn StorageService::volumes(
  self : StorageService,
  client : Client,
) -> TypedCollection[Volume] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.volumes_uri.value().unwrap_or(""),
    Resource::volume,
  )
}
