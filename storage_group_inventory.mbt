///|
/// One reported SCSI logical unit number and its declared volume target.
pub struct StorageGroupVolumeMapping {
  logical_unit_number : Field[String]
  volume_uri : Field[String]
}

///|
/// A storage group's identity, reported status and ordered inline volume mappings.
pub struct StorageGroup {
  resource : Resource
  status : Field[Health]
  mapped_volumes : Field[Array[Field[StorageGroupVolumeMapping]]]
}

///|
fn storage_group_lun(value : Json) -> String raise RedfishError {
  match value {
    String(text) => text
    Number(_, repr=Some(digits)) if digits.iter().all(c => c >= '0' && c <= '9') =>
      digits
    _ => safe_integer_value(value).to_int64().to_string()
  }
}

///|
/// Decodes reported mappings in place. A LUN belongs to its group; reading it
/// never fetches the volume or derives a URI from the LUN.
pub fn Resource::storage_group(self : Resource) -> StorageGroup raise RedfishError {
  {
    resource: self,
    status: read_field(self.json, "Status", parse_health),
    mapped_volumes: read_array(self.json, "MappedVolumes", row => {
      match row {
        Null => Null
        _ => Value({
          logical_unit_number: read_field(row, "LogicalUnitNumber", storage_group_lun),
          volume_uri: read_field(row, "Volume", link_uri),
        })
      }
    }),
  }
}

///|
/// Returns the member URIs in the group's legacy top-level Volumes array.
pub fn StorageGroup::volume_uris(
  self : StorageGroup,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "Volumes", value => collection_link(value))
}

///|
/// Reads the declared Volumes members in order, retaining failures by URI.
/// MappedVolumes rows are read separately from the group.
pub async fn StorageGroup::volumes(
  self : StorageGroup,
  client : Client,
) -> TypedCollection[Volume] {
  client.get_objects(self.volume_uris().value().unwrap_or([]), Resource::volume)
}

///|
/// Returns the storage groups in the volume's own Links.StorageGroups array.
pub fn Volume::storage_group_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "StorageGroups", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads the declared storage groups in order and retains failures by URI.
pub async fn Volume::storage_groups(
  self : Volume,
  client : Client,
) -> TypedCollection[StorageGroup] {
  client.get_objects(
    self.storage_group_uris().value().unwrap_or([]),
    Resource::storage_group,
  )
}

///|
async fn StorageGroup::linked_groups(
  self : StorageGroup,
  client : Client,
  key : String,
) -> TypedCollection[StorageGroup] {
  let links = nested_field(
    self.resource.json,
    "Links",
    key,
    typed_collection_array,
  )
  client.get_objects(
    links.value().unwrap_or([]).map(collection_link),
    Resource::storage_group,
  )
}

///|
/// Reads only the direct members of Links.ChildStorageGroups, in declared order.
pub async fn StorageGroup::child_storage_groups(
  self : StorageGroup,
  client : Client,
) -> TypedCollection[StorageGroup] {
  self.linked_groups(client, "ChildStorageGroups")
}

///|
/// Reads only the direct members of Links.ParentStorageGroups, in declared order.
pub async fn StorageGroup::parent_storage_groups(
  self : StorageGroup,
  client : Client,
) -> TypedCollection[StorageGroup] {
  self.linked_groups(client, "ParentStorageGroups")
}

///|
async fn StorageGroup::read_endpoint_groups(
  self : StorageGroup,
  client : Client,
  key : String,
) -> TypedCollection[EndpointGroup] {
  let paths = read_array(self.resource.json, key, value => collection_link(value))
  client.get_objects(paths.value().unwrap_or([]), Resource::endpoint_group)
}

///|
/// Reads the groups in the storage group's top-level ClientEndpointGroups array.
pub async fn StorageGroup::client_endpoint_groups(
  self : StorageGroup,
  client : Client,
) -> TypedCollection[EndpointGroup] {
  self.read_endpoint_groups(client, "ClientEndpointGroups")
}

///|
/// Reads the groups in the storage group's top-level ServerEndpointGroups array.
pub async fn StorageGroup::server_endpoint_groups(
  self : StorageGroup,
  client : Client,
) -> TypedCollection[EndpointGroup] {
  self.read_endpoint_groups(client, "ServerEndpointGroups")
}

///|
/// Reads the storage subsystem's declared StorageGroups collection. Successful
/// groups retain their order and a failed member is keyed by its URI.
pub async fn Storage::storage_groups(
  self : Storage,
  client : Client,
) -> TypedCollection[StorageGroup] {
  let path = match self.resource.json {
    { "StorageGroups": value, .. } => collection_link(value)
    _ => ""
  }
  client.get_collection_objects(path, Resource::storage_group)
}
