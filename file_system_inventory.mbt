///|
/// Selected file-system identity and reported block geometry.
pub struct FileSystem {
  resource : Resource
  block_size_bytes : Field[Int64]
}

///|
/// Decodes file-system metadata without opening shares or file content.
pub fn Resource::file_system(self : Resource) -> FileSystem raise RedfishError {
  {
    resource: self,
    block_size_bytes: read_field(self.json, "BlockSizeBytes", model_integer),
  }
}

///|
/// Reads the durable identifiers declared at the root of this file system.
pub fn FileSystem::identifiers(
  self : FileSystem,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
/// Returns the file system's reported Data capacity category without computing a total.
pub fn FileSystem::data_capacity(
  self : FileSystem,
) -> Field[StorageCapacityInfo] raise RedfishError {
  nested_field(self.resource.json, "Capacity", "Data", parse_storage_capacity_info)
}

///|
/// Reads a known file-system metadata URI, not a filesystem mount or share.
pub async fn Client::get_file_system(self : Client, uri : String) -> FileSystem {
  self.get(uri).file_system()
}

///|
/// Lists a known file-system collection without requesting expansion.
pub async fn Client::list_referenced_file_systems(
  self : Client,
  uri : String,
) -> TypedCollection[FileSystem] {
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::file_system)
}

///|
/// Returns the file-system collection advertised by this storage service.
pub fn StorageService::file_systems_uri(
  self : StorageService,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "FileSystems", link_uri)
}

///|
/// Reads the advertised file-system metadata collection, not file contents.
pub async fn StorageService::file_systems(
  self : StorageService,
  client : Client,
) -> TypedCollection[FileSystem] {
  client.list_referenced_file_systems(self.file_systems_uri().value().unwrap_or(""))
}

///|
/// Returns the reported remaining Data category, without deriving it from capacity.
pub fn FileSystem::remaining_data_capacity(
  self : FileSystem,
) -> Field[StorageCapacityInfo] raise RedfishError {
  nested_field(self.resource.json, "RemainingCapacity", "Data", parse_storage_capacity_info)
}

///|
/// Returns the reported remaining percentage without computing or clamping it.
pub fn FileSystem::remaining_capacity_percent(
  self : FileSystem,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RemainingCapacityPercent", model_integer)
}

///|
/// Returns the reported allocation cluster size in bytes, not the block size.
pub fn FileSystem::cluster_size_bytes(
  self : FileSystem,
) -> Field[UInt64] raise RedfishError {
  read_field(self.resource.json, "ClusterSizeBytes", model_unsigned)
}

///|
/// Returns the reported filename byte limit, without converting it to characters.
pub fn FileSystem::max_file_name_length_bytes(
  self : FileSystem,
) -> Field[UInt64] raise RedfishError {
  read_field(self.resource.json, "MaxFileNameLengthBytes", model_unsigned)
}

///|
/// Returns whether the service reports preserving the case of file names.
pub fn FileSystem::case_preserved(
  self : FileSystem,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "CasePreserved", bool_value)
}

///|
/// Returns whether the service reports case-sensitive names, independently of preservation.
pub fn FileSystem::case_sensitive(
  self : FileSystem,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "CaseSensitive", bool_value)
}

///|
fn file_system_nullable_text(value : Json) -> Field[String] raise RedfishError {
  match value {
    Null => Null
    value => Value(string_value(value))
  }
}

///|
/// Returns advertised IO capability names, not permissions on a share or file.
pub fn FileSystem::access_capabilities(
  self : FileSystem,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "AccessCapabilities", file_system_nullable_text)
}

///|
/// Returns advertised encodings without selecting one or accessing file content.
pub fn FileSystem::character_code_sets(
  self : FileSystem,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "CharacterCodeSet", file_system_nullable_text)
}

///|
/// Returns the capacity-source rows supplied on this file system, in wire order.
/// Does not resolve a provider, inspect its capacity, or add the rows together.
pub fn FileSystem::capacity_sources(
  self : FileSystem,
) -> Field[Array[StorageCapacitySource]] raise RedfishError {
  read_array(self.resource.json, "CapacitySources", parse_storage_capacity_source)
}

///|
/// Returns the reported total, without replacing it with the number of inline rows.
pub fn FileSystem::capacity_sources_count(
  self : FileSystem,
) -> Field[Int64] raise RedfishError {
  read_field(
    self.resource.json, "CapacitySources@odata.count", storage_inventory_count,
  )
}

///|
/// Reads the number of capacity sources reported available if an equivalent source fails.
pub fn FileSystem::recoverable_capacity_source_count(
  self : FileSystem,
) -> Field[Int64] raise RedfishError {
  read_field(
    self.resource.json, "RecoverableCapacitySourceCount", exact_storage_inventory_count,
  )
}

///|
/// Returns the file system's reported replication state, without changing it.
pub fn FileSystem::replication_enabled(
  self : FileSystem,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ReplicationEnabled", bool_value)
}

///|
/// Returns reported replica reference text, including remote URIs, as data only.
pub fn FileSystem::replica_target_uris(
  self : FileSystem,
) -> Field[Array[String]] raise RedfishError {
  read_replica_target_references(self.resource.json)
}

///|
/// Returns the reported replica target count; no inference from inline references.
pub fn FileSystem::replica_targets_count(
  self : FileSystem,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "ReplicaTargets@odata.count", storage_inventory_count)
}
