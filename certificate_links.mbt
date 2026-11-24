///|
/// Reads ServiceRoot.CertificateService with consume-once inline content and nil links.
/// Nil results use Null; later calls on the same root use the advertised URI.
/// Does not invoke certificate actions.
pub async fn Client::certificate_service(
  self : Client,
  root : Resource,
) -> Field[Resource] {
  self.resolved_service_resource(root, "CertificateService")
}

///|
/// Reads CertificateService.CertificateLocations with the same singleton lifecycle.
/// Id-bearing inline data is used once; nil results use Null.
pub async fn Client::certificate_locations(
  self : Client,
  service : Resource,
) -> Field[Resource] {
  self.resolved_service_resource(service, "CertificateLocations")
}

///|
/// Follows an owner's Certificates Link using the existing typed collection reader.
/// Missing/null/empty links and empty collections yield Null items. Service order,
/// duplicates, inline members and partial successes with per-URI failures are retained.
/// Migrating callers read result.items and result.failures instead of matching Field.
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     owner : @moonredfish.Resource,
///   ) {
///     let certificates = client.certificates(owner)
///     ignore(certificates.items)
///     ignore(certificates.failures)
///     ignore(client.boot_certificates(owner).items)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::certificates(
  self : Client,
  owner : Resource,
) -> TypedCollection[Certificate] {
  let path = match owner.json {
    { "Certificates": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_certificates(path)
}

///|
/// Reads only ComputerSystem.Boot.Certificates with the same partial-result contract.
/// Missing/null Boot is the zero Boot object and yields nil items, without falling
/// back to top-level Certificates. Does not change boot settings or use certificates.
pub async fn Client::boot_certificates(
  self : Client,
  system : Resource,
) -> TypedCollection[Certificate] {
  let boot = model_object(system.json, "Boot")
  let path = match boot {
    { "Certificates": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_certificates(path)
}

///|
fn certificate_link_paths(
  owner : Resource,
  key : String,
) -> Array[String] raise RedfishError {
  let links = model_object(owner.json, "Links")
  match read_field(links, key, typed_collection_array) {
    Missing | Null => []
    Value(values) => values.map(collection_link)
  }
}

///|
/// Reads CertificateLocations.Links.Certificates through GETs in link order.
/// Duplicates are retained; inline fields in links do not replace GETs.
/// Missing/null/empty arrays yield Null items. Successful reads coexist with
/// per-URI failures. Migrating callers inspect both .items and .failures.
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     owner : @moonredfish.Resource,
///   ) {
///     let result = client.certificate_location_certificates(owner)
///     ignore(result.items)
///     ignore(result.failures)
///     ignore(client.certificate_subjects(owner).items)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::certificate_location_certificates(
  self : Client,
  locations : Resource,
) -> TypedCollection[Certificate] {
  self.get_objects(
    certificate_link_paths(locations, "Certificates"),
    Resource::certificate,
  )
}

///|
/// Reads Certificate.Links.Subjects with the same partial-result contract.
/// Each link is fetched once per occurrence, without following returned Subjects.
pub async fn Client::certificate_subjects(
  self : Client,
  certificate : Resource,
) -> TypedCollection[Certificate] {
  self.get_objects(
    certificate_link_paths(certificate, "Subjects"),
    Resource::certificate,
  )
}
