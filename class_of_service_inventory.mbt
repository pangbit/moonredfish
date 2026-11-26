///|
/// Selected identity and reported definition version of a Swordfish service class.
pub struct ClassOfService {
  resource : Resource
  version : Field[String]
}

///|
/// Decodes metadata without interpreting or traversing service policies.
pub fn Resource::class_of_service(
  self : Resource,
) -> ClassOfService raise RedfishError {
  {
    resource: self,
    version: read_field(self.json, "ClassOfServiceVersion", string_value),
  }
}

///|
/// Reads a known service class without opening its lines of service.
pub async fn Client::get_class_of_service(
  self : Client,
  uri : String,
) -> ClassOfService {
  self.get(uri).class_of_service()
}

///|
/// Lists a known service-class collection without requesting expansion.
pub async fn Client::list_referenced_classes_of_service(
  self : Client,
  uri : String,
) -> TypedCollection[ClassOfService] {
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::class_of_service)
}

///|
/// Returns the independently declared classes of service for this storage pool.
pub fn StoragePool::classes_of_service_uri(
  self : StoragePool,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ClassesOfService", link_uri)
}

///|
/// Reads only summaries from the pool's advertised service-class collection.
pub async fn StoragePool::classes_of_service(
  self : StoragePool,
  client : Client,
) -> TypedCollection[ClassOfService] {
  client.list_referenced_classes_of_service(
    self.classes_of_service_uri().value().unwrap_or(""),
  )
}

///|
/// Returns this file system's own class declaration, not a storage default.
pub fn FileSystem::class_of_service_uri(
  self : FileSystem,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ClassOfService", link_uri)
}

///|
/// Reads one explicitly linked class summary without visiting lines of service.
pub async fn FileSystem::class_of_service(
  self : FileSystem,
  client : Client,
) -> Field[ClassOfService] {
  match self.class_of_service_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_class_of_service(uri))
  }
}

///|
/// Returns the class link declared by this storage group.
pub fn StorageGroup::class_of_service_uri(
  self : StorageGroup,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ClassOfService", link_uri)
}

///|
/// Reads the group's assigned class summary in one hop.
pub async fn StorageGroup::class_of_service(
  self : StorageGroup,
  client : Client,
) -> Field[ClassOfService] {
  match self.class_of_service_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_class_of_service(uri))
  }
}

///|
/// Returns this volume's own class declaration, not a pool or service default.
pub fn Volume::class_of_service_uri(
  self : Volume,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ClassOfService", link_uri)
}

///|
/// Reads one explicitly linked class summary without visiting lines of service.
pub async fn Volume::class_of_service(
  self : Volume,
  client : Client,
) -> Field[ClassOfService] {
  match self.class_of_service_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_class_of_service(uri))
  }
}
