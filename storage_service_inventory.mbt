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
/// Reads the storage service summary at an already-known URI.
pub async fn Client::get_storage_service(
  self : Client,
  path : String,
) -> StorageService {
  self.get(path).storage_service()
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
