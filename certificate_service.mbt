///|
/// Reported automatic-enrollment capabilities, not permission to enroll.
pub struct AutomaticCertificateEnrollment {
  certificates_supported : Field[Array[CertificateUsageType]]
  enrollment_types : Field[Array[EnrollmentProtocolType]]
  service_enabled : Field[Bool]
}

///|
/// Certificate-service metadata and its three resolved read-only links.
pub struct CertificateService {
  resource : Resource
  automatic_certificate_enrollment : AutomaticCertificateEnrollment
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv certificate_enrollments_link : ResolvedLink
  priv certificate_locations_link : ResolvedLink
  priv enrollment_ca_certificates_link : ResolvedLink
}

///|
fn certificate_service_link(resource : Resource, key : String) -> ResolvedLink {
  let raw = match resource.json {
    Object(fields) => fields.get(key).unwrap_or(@json.null)
    _ => @json.null
  }
  resolved_link_with_state(raw, resource.consumed_singletons, key)
}

///|
/// Decodes certificate-service metadata. No GenerateCSR, replacement, enrollment
/// or other state-changing operation is exposed by this view.
///
/// ```mbt check
/// test {
///   let service = @moonredfish.parse_resource("/redfish/v1/CertificateService", {
///     "AutomaticCertificateEnrollment": {
///       "CertificatesSupported": ["Web"],
///       "EnrollmentTypes": ["ACME"],
///       "ServiceEnabled": true,
///     },
///   }).certificate_service()
///   assert_eq(
///     service.automatic_certificate_enrollment.service_enabled.value(),
///     Some(true),
///   )
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_certificate_service(uri))
///     ignore(client.list_referenced_certificate_services(uri).failures)
///     ignore(service.certificate_locations(client))
///     ignore(service.certificate_enrollments(client))
///     ignore(service.enrollment_ca_certificates(client))
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::certificate_service(
  self : Resource,
) -> CertificateService raise RedfishError {
  let automatic = model_object(self.json, "AutomaticCertificateEnrollment")
  {
    resource: self,
    automatic_certificate_enrollment: {
      certificates_supported: model_strings(automatic, "CertificatesSupported"),
      enrollment_types: model_strings(automatic, "EnrollmentTypes"),
      service_enabled: model_bool(automatic, "ServiceEnabled"),
    },
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    certificate_enrollments_link: certificate_service_link(
      self, "CertificateEnrollments",
    ),
    certificate_locations_link: certificate_service_link(
      self, "CertificateLocations",
    ),
    enrollment_ca_certificates_link: certificate_service_link(
      self, "EnrollmentCACertificates",
    ),
  }
}

///|
/// Reads one CertificateService resource with existing byte and operation limits.
pub async fn Client::get_certificate_service(
  self : Client,
  path : String,
) -> CertificateService {
  self.read_service_resource(path).certificate_service()
}

///|
/// Reads CertificateService collections with inline members and partial failures.
pub async fn Client::list_referenced_certificate_services(
  self : Client,
  path : String,
) -> TypedCollection[CertificateService] {
  self.read_typed_collection(path, Resource::certificate_service)
}

///|
/// Resolves CertificateEnrollments as one enrollment, matching the pinned API.
/// Id-bearing inline content is consumed once before falling back to its URI.
pub async fn CertificateService::certificate_enrollments(
  self : CertificateService,
  client : Client,
) -> Field[CertificateEnrollment] {
  client.resolve_or_get(
    self.certificate_enrollments_link,
    Resource::certificate_enrollment,
  )
}

///|
/// Resolves CertificateLocations with the same consume-once inline lifecycle.
pub async fn CertificateService::certificate_locations(
  self : CertificateService,
  client : Client,
) -> Field[CertificateLocations] {
  client.resolve_or_get(
    self.certificate_locations_link,
    Resource::certificate_locations,
  )
}

///|
/// Resolves EnrollmentCACertificates as one Certificate, matching GoFish v0.27.0.
/// Despite the property name, this entry point does not read a collection.
pub async fn CertificateService::enrollment_ca_certificates(
  self : CertificateService,
  client : Client,
) -> Field[Certificate] {
  client.resolve_or_get(
    self.enrollment_ca_certificates_link,
    Resource::certificate,
  )
}
