///|
/// Returns the source link as declared, including an explicitly empty link.
pub fn Volume::cache_volume_source_uri(
  self : Volume,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "CacheVolumeSource", value => {
    collection_link(value)
  })
}

///|
/// Fetches the declared source volume once. An empty link has no target.
pub async fn Volume::cache_volume_source(
  self : Volume,
  client : Client,
) -> Field[Volume] {
  match self.cache_volume_source_uri() {
    Missing => Missing
    Null | Value("") => Null
    Value(uri) => Value(client.get(uri).volume())
  }
}

///|
/// Returns the declared data-volume links in order without reading any targets.
pub fn Volume::cache_data_volume_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "CacheDataVolumes", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads the declared data volumes once per link, retaining member failures by URI.
pub async fn Volume::cache_data_volumes(
  self : Volume,
  client : Client,
) -> TypedCollection[Volume] {
  client.get_objects(
    self.cache_data_volume_uris().value().unwrap_or([]),
    Resource::volume,
  )
}
