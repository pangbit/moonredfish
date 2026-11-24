///|
/// Reported certificate identity, not a parsed or verified X.509 identity.
pub struct CertificateIdentifier {
  json : Json
  city : Field[String]
  common_name : Field[String]
  country : Field[String]
  display_string : Field[String]
  email : Field[String]
  organization : Field[String]
  organizational_unit : Field[String]
  state : Field[String]
  additional_common_names : Field[Array[String]]
  additional_organizational_units : Field[Array[String]]
  alternative_names : Field[Array[String]]
  domain_components : Field[Array[String]]
}

///|
fn parse_certificate_identifier(
  value : Json,
) -> CertificateIdentifier raise RedfishError {
  require_object(value)
  {
    json: value,
    city: model_string(value, "City"),
    common_name: model_string(value, "CommonName"),
    country: model_string(value, "Country"),
    display_string: model_string(value, "DisplayString"),
    email: model_string(value, "Email"),
    organization: model_string(value, "Organization"),
    organizational_unit: model_string(value, "OrganizationalUnit"),
    state: model_string(value, "State"),
    additional_common_names: model_strings(value, "AdditionalCommonNames"),
    additional_organizational_units: model_strings(
      value, "AdditionalOrganizationalUnits",
    ),
    alternative_names: model_strings(value, "AlternativeNames"),
    domain_components: model_strings(value, "DomainComponents"),
  }
}

///|
/// Reported SPDM slot only. Reading it does not communicate using SPDM.
pub struct CertificateSPDM {
  json : Json
  slot_id : Field[Int64]
}

///|
/// Reported metadata only; no parsing, trust installation, validation or renewal.
pub struct Certificate {
  resource : Resource
  certificate_string : Field[String]
  certificate_type : Field[CertificateType]
  fingerprint : Field[String]
  fingerprint_hash_algorithm : Field[String]
  serial_number : Field[String]
  signature_algorithm : Field[String]
  uefi_signature_owner : Field[String]
  valid_not_after : Field[String]
  valid_not_before : Field[String]
  certificate_usage_types : Field[Array[CertificateUsageType]]
  key_usage : Field[Array[KeyUsage]]
  issuer : Field[CertificateIdentifier]
  subject : Field[CertificateIdentifier]
  status : Field[Health]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  spdm : CertificateSPDM
}

///|
/// Go scalar/struct/nil-slice defaults; original presence stays in Resource.json.
/// Issuer, Subject and Status are Value even when absent/null in the source.
/// Full Entity, Status, action and write-only Password APIs remain unmapped.
pub fn Resource::certificate(self : Resource) -> Certificate raise RedfishError {
  let spdm = model_object(self.json, "SPDM")
  let status = model_object(self.json, "Status")
  {
    resource: self,
    certificate_string: model_string(self.json, "CertificateString"),
    certificate_type: model_string(self.json, "CertificateType"),
    fingerprint: model_string(self.json, "Fingerprint"),
    fingerprint_hash_algorithm: model_string(
      self.json,
      "FingerprintHashAlgorithm",
    ),
    serial_number: model_string(self.json, "SerialNumber"),
    signature_algorithm: model_string(self.json, "SignatureAlgorithm"),
    uefi_signature_owner: model_string(self.json, "UefiSignatureOwner"),
    valid_not_after: model_string(self.json, "ValidNotAfter"),
    valid_not_before: model_string(self.json, "ValidNotBefore"),
    certificate_usage_types: model_strings(self.json, "CertificateUsageTypes"),
    key_usage: model_strings(self.json, "KeyUsage"),
    issuer: Value(
      parse_certificate_identifier(model_object(self.json, "Issuer")),
    ),
    subject: Value(
      parse_certificate_identifier(model_object(self.json, "Subject")),
    ),
    status: Value({
      json: status,
      state: model_string(status, "State"),
      health: model_string(status, "Health"),
      health_rollup: model_string(status, "HealthRollup"),
    }),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    spdm: {
      json: spdm,
      slot_id: model_optional(read_field(spdm, "SlotId", model_integer)),
    },
  }
}
