///|
/// Reported outlet group identity, health and member declarations.
pub struct OutletGroup {
  resource : Resource
  group_type : Field[String]
  outlet_links : Field[Array[String]]
  group_links : Field[Array[String]]
  status : Field[Health]
}

///|
fn outlet_group_links(
  value : Json,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(value, "Links", key, entries => {
    typed_collection_array(entries).map(link_uri)
  })
}

///|
/// Decodes a group locally, without following members or interpreting power state.
pub fn Resource::outlet_group(
  self : Resource,
) -> OutletGroup raise RedfishError {
  let json = self.json
  {
    resource: self,
    group_type: read_field(json, "OutletGroupType", string_value),
    outlet_links: outlet_group_links(json, "Outlets"),
    group_links: outlet_group_links(json, "OutletGroups"),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads the declared metadata of an already-known outlet group.
pub async fn Client::get_outlet_group(self : Client, path : String) -> OutletGroup {
  self.get(path).outlet_group()
}

///|
/// Lists the advertised outlet group resources without following group members.
pub async fn PowerDistribution::outlet_groups(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[OutletGroup] {
  let uri = read_field(self.resource.json, "OutletGroups", link_uri).value().unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::outlet_group)
}
