///|
/// A declared registry file location, not an automatic download target.
pub struct MessageRegistryFileLocation {
  language : Field[String]
  uri : Field[String]
  publication_uri : Field[String]
  archive_uri : Field[String]
  archive_file : Field[String]
}

///|
/// Reported registry locator metadata. Registry preserves the name and version text.
pub struct MessageRegistryFile {
  resource : Resource
  registry : Field[String]
  languages : Field[Array[String]]
  locations : Field[Array[MessageRegistryFileLocation]]
}

///|
fn parse_registry_file_location(json : Json) -> MessageRegistryFileLocation raise RedfishError {
  {
    language: read_field(json, "Language", string_value),
    uri: read_field(json, "Uri", string_value),
    publication_uri: read_field(json, "PublicationUri", string_value),
    archive_uri: read_field(json, "ArchiveUri", string_value),
    archive_file: read_field(json, "ArchiveFile", string_value),
  }
}

///|
/// Decodes locator metadata without opening a local or external registry file.
pub fn Resource::message_registry_file(
  self : Resource,
) -> MessageRegistryFile raise RedfishError {
  let json = self.json
  {
    resource: self,
    registry: read_field(json, "Registry", string_value),
    languages: read_array(json, "Languages", string_value),
    locations: read_array(json, "Location", parse_registry_file_location),
  }
}

///|
/// Reads a registry locator resource at an already-known Redfish URI.
pub async fn Client::get_message_registry_file(
  self : Client,
  path : String,
) -> MessageRegistryFile {
  self.get(path).message_registry_file()
}

///|
/// Lists only the locator resources in the root's advertised Registries collection.
pub async fn Client::list_message_registry_files(
  self : Client,
  root : Resource,
) -> TypedCollection[MessageRegistryFile] {
  let uri = read_field(root.json, "Registries", link_uri).value().unwrap_or("")
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::message_registry_file)
}
