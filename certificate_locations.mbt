///|
/// Certificate-location metadata and its original resource representation.
pub struct CertificateLocations {
  resource : Resource
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
}

///|
/// Decodes location metadata without installing or validating certificates.
///
/// ```mbt check
/// test {
///   let locations = @moonredfish.parse_resource(
///     "/redfish/v1/CertificateService/CertificateLocations",
///     { "@odata.type": "#CertificateLocations.v1_0_4.CertificateLocations" },
///   ).certificate_locations()
///   assert_eq(
///     locations.odata_type.value(),
///     Some("#CertificateLocations.v1_0_4.CertificateLocations"),
///   )
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_certificate_locations(uri))
///     ignore(client.list_referenced_certificate_locations(uri).failures)
///     ignore(locations.certificates(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::certificate_locations(
  self : Resource,
) -> CertificateLocations raise RedfishError {
  {
    resource: self,
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
  }
}

///|
/// Reads one CertificateLocations resource with existing GET limits.
pub async fn Client::get_certificate_locations(
  self : Client,
  path : String,
) -> CertificateLocations {
  self.read_service_resource(path).certificate_locations()
}

///|
/// Reads CertificateLocations collections with the shared partial-result contract.
pub async fn Client::list_referenced_certificate_locations(
  self : Client,
  path : String,
) -> TypedCollection[CertificateLocations] {
  self.read_typed_collection(path, Resource::certificate_locations)
}

///|
/// Reads Links.Certificates in link order through the existing typed link reader.
pub async fn CertificateLocations::certificates(
  self : CertificateLocations,
  client : Client,
) -> TypedCollection[Certificate] {
  client.certificate_location_certificates(self.resource)
}
