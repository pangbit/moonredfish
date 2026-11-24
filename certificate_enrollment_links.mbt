///|
fn enrollment_certificate_path(
  enrollment : CertificateEnrollment,
  key : String,
) -> String raise RedfishError {
  let links = model_object(enrollment.resource.json, "Links")
  match links {
    Object(fields) =>
      match fields.get(key) {
        Some(value) => collection_link(value)
        None => ""
      }
    _ => ""
  }
}

///|
/// Reads Links.CACertificates in link order, retaining duplicates and failures.
/// Inline fields in a link do not replace its advertised GET.
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     enrollment : @moonredfish.CertificateEnrollment,
///   ) {
///     ignore(enrollment.ca_certificates(client).items)
///     ignore(enrollment.enrolled_certificate(client))
///     ignore(enrollment.enrolled_certificate_location(client))
///   }
///   ignore(read)
/// }
/// ```
pub async fn CertificateEnrollment::ca_certificates(
  self : CertificateEnrollment,
  client : Client,
) -> TypedCollection[Certificate] {
  client.get_objects(
    certificate_link_paths(self.resource, "CACertificates"),
    Resource::certificate,
  )
}

///|
/// Reads Links.EnrolledCertificate, or returns Null for an absent or empty link.
pub async fn CertificateEnrollment::enrolled_certificate(
  self : CertificateEnrollment,
  client : Client,
) -> Field[Certificate] {
  let path = enrollment_certificate_path(self, "EnrolledCertificate")
  if path == "" {
    Null
  } else {
    Value(client.get_certificate(path))
  }
}

///|
/// Reads Links.EnrolledCertificateLocation using the pinned reference's
/// single-Certificate return type, or Null for an absent or empty link.
pub async fn CertificateEnrollment::enrolled_certificate_location(
  self : CertificateEnrollment,
  client : Client,
) -> Field[Certificate] {
  let path = enrollment_certificate_path(self, "EnrolledCertificateLocation")
  if path == "" {
    Null
  } else {
    Value(client.get_certificate(path))
  }
}
