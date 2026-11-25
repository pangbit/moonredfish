///|
/// Lists the manager summaries explicitly advertised by the fetched service root.
/// Available members retain order and failures retain their full declared URI.
pub async fn Client::list_managers(
  self : Client,
  root : Resource,
) -> TypedCollection[ManagerInfo] {
  let uri = read_field(root.json, "Managers", link_uri).value().unwrap_or("")
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::manager_info)
}
