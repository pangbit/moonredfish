///|
fn read_replica_target_references(
  json : Json,
) -> Field[Array[String]] raise RedfishError {
  read_array(json, "ReplicaTargets", value => {
    guard optional_string(value, "@odata.id") is Some(uri) && !uri.is_empty() else {
      raise InvalidResponse("missing replica target reference")
    }
    uri
  })
}

///|
/// Reports the role and current state recorded in a volume's inline ReplicaInfo.
pub struct VolumeReplicaInfo {
  role : Field[String]
  state : Field[String]
}

///|
/// Reads the saved role and state independently, including a reported legacy role.
pub fn Volume::replica_info(
  self : Volume,
) -> Field[VolumeReplicaInfo] raise RedfishError {
  read_field(self.resource.json, "ReplicaInfo", info => {
    role: read_field(info, "ReplicaRole", string_value),
    state: read_field(info, "ReplicaState", string_value),
  })
}

///|
/// Returns the volume's reported replication state, without changing it.
pub fn Volume::replication_enabled(
  self : Volume,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ReplicationEnabled", bool_value)
}

///|
/// Returns the volume's declared replica object references as URI text only.
pub fn Volume::replica_target_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  read_replica_target_references(self.resource.json)
}

///|
/// Returns the reported count, independently of supplied target references.
pub fn Volume::replica_targets_count(
  self : Volume,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "ReplicaTargets@odata.count", storage_inventory_count)
}

///|
/// Returns the independently reported remote replica text, never request paths.
pub fn Volume::remote_replica_target_uris(
  self : Volume,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "RemoteReplicaTargets", value => {
    match value {
      Null => Null
      value => Value(string_value(value))
    }
  })
}

///|
/// Returns the pool's reported replication flag, without changing it.
pub fn StoragePool::replication_enabled(
  self : StoragePool,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ReplicationEnabled", bool_value)
}

///|
/// Returns the reported number of available replacement sources, not a derived count.
pub fn StoragePool::recoverable_capacity_source_count(
  self : StoragePool,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RecoverableCapacitySourceCount", model_integer)
}
