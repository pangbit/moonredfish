///|
/// A freshly decoded resource or the original value alongside its read error.
pub struct ReloadResult {
  resource : Resource
  error : Error?
}

///|
/// Reloads a resource using caller-supplied headers. A 304 returns the original
/// resource with NotModified; every other error also leaves the original in place.
///
/// ```mbt check
/// test {
///   let resource = @moonredfish.parse_resource("/redfish/v1/Systems/1", {})
///   let read = async fn(client : @moonredfish.Client) {
///     ignore(resource.refresh(client))
///   }
///   ignore(read)
/// }
/// ```
pub async fn Resource::reload(
  self : Resource,
  client : Client,
  headers~ : Map[String, String] = Map([]),
) -> ReloadResult {
  if self.uri == "" {
    return {
      resource: self,
      error: Some(InvalidResponse("resource has no @odata.id")),
    }
  }
  {
    resource: client.read_resource_with_headers(self.uri, headers),
    error: None,
  } catch {
    error => { resource: self, error: Some(error), }
  }
}

///|
/// Sends If-None-Match when an ETag is available, otherwise reloads unconditionally.
pub async fn Resource::refresh(
  self : Resource,
  client : Client,
) -> ReloadResult {
  let headers : Map[String, String] = Map([])
  if self.etag != "" {
    headers["If-None-Match"] = self.etag
  }
  self.reload(client, headers~)
}

///|
/// Returns true only for a 412 Precondition Failed HTTP error.
pub fn is_412_precondition_failed(error : Error) -> Bool {
  match error {
    HttpStatus(412) => true
    DetailedHttpStatus(info) => info.status == 412
    _ => false
  }
}
