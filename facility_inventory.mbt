///|
/// Selected facility identity, reported type and status. Does not load peers.
pub struct Facility {
  resource : Resource
  facility_type : Field[String]
  status : Field[Health]
}

///|
/// Decodes reported facility type and health without interpreting either.
pub fn Resource::facility(self : Resource) -> Facility raise RedfishError {
  {
    resource: self,
    facility_type: read_field(self.json, "FacilityType", string_value),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the declared facility URI and decodes its selected read model.
pub async fn Client::get_facility(self : Client, uri : String) -> Facility {
  self.get(uri).facility()
}

///|
/// Lists an explicitly supplied facility collection without automatic expansion.
pub async fn Client::list_referenced_facilities(
  self : Client,
  uri : String,
) -> TypedCollection[Facility] {
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::facility)
}

///|
/// Lists only the Facilities collection advertised by this service root.
pub async fn Client::list_facilities(
  self : Client,
  root : Resource,
) -> TypedCollection[Facility] {
  let uri = read_field(root.json, "Facilities", link_uri).value().unwrap_or("")
  self.list_referenced_facilities(uri)
}
