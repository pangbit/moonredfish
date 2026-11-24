///|
/// Removes a gzip suffix while preserving the surrounding ETag quotes.
fn sanitize_etag(etag : String) -> String {
  if etag.has_suffix("-gzip\"") {
    etag[:etag.length() - 6].to_owned() + "\""
  } else {
    etag
  }
}

///|
/// Returns the declared JSON ETag or the captured HTTP ETag, or an empty string.
pub fn Resource::get_etag(self : Resource) -> String {
  self.etag
}

///|
/// Replaces the resource ETag without changing its original parsed JSON.
pub fn Resource::set_etag(self : Resource, tag : String) -> Unit {
  self.etag = tag
}

///|
/// Controls whether Headers removes leading and trailing ETag quotes.
pub fn Resource::strip_etag_quotes(self : Resource, enabled : Bool) -> Unit {
  self.strip_etag_quotes = enabled
}

///|
/// Controls whether the resource omits its If-Match header.
pub fn Resource::disable_etag_match(self : Resource, disabled : Bool) -> Unit {
  self.disable_etag_match = disabled
}

///|
/// Returns whether If-Match generation is disabled.
pub fn Resource::is_etag_match_disabled(self : Resource) -> Bool {
  self.disable_etag_match
}

///|
/// Builds conditional request headers. Stripping quotes updates the stored ETag,
/// matching GoFish's observable Headers behavior; original parsed JSON is unchanged.
///
/// ```mbt check
/// test {
///   let resource = @moonredfish.parse_resource("/redfish/v1/Systems/1", {
///     "@odata.etag": "\"v1\"",
///   })
///   assert_eq(resource.get_etag(), "\"v1\"")
///   resource.strip_etag_quotes(true)
///   assert_eq(resource.headers().get("If-Match"), Some("v1"))
///   assert_eq(resource.get_etag(), "v1")
///   resource.set_etag("\"v2\"")
///   resource.disable_etag_match(true)
///   assert_true(resource.is_etag_match_disabled())
///   assert_true(resource.headers().is_empty())
/// }
/// ```
pub fn Resource::headers(self : Resource) -> Map[String, String] {
  let headers : Map[String, String] = Map([])
  if self.etag != "" && !self.disable_etag_match {
    if self.strip_etag_quotes {
      self.etag = self.etag.trim(chars="\"").to_owned()
    }
    headers["If-Match"] = self.etag
  }
  headers
}
