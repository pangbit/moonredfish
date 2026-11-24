///|
pub type ACMEChallengeType = String

///|
pub const HTTP01ACMEChallengeType : ACMEChallengeType = "Http01"

///|
pub const DNS01ACMEChallengeType : ACMEChallengeType = "Dns01"

///|
pub type EnrollmentProtocolType = String

///|
pub const ACMEEnrollmentProtocolType : EnrollmentProtocolType = "ACME"

///|
pub const SCEPEnrollmentProtocolType : EnrollmentProtocolType = "SCEP"

///|
pub const OEMEnrollmentProtocolType : EnrollmentProtocolType = "OEM"

///|
pub type LastOperationType = String

///|
pub const RenewLastOperationType : LastOperationType = "Renew"

///|
pub const UpdateAcmeEmailLastOperationType : LastOperationType = "UpdateAcmeEmail"

///|
pub type OperationStatus = String

///|
pub const SuccessOperationStatus : OperationStatus = "Success"

///|
pub const FailedOperationStatus : OperationStatus = "Failed"

///|
pub const InProgressOperationStatus : OperationStatus = "InProgress"

///|
pub const UnknownOperationStatus : OperationStatus = "Unknown"

///|
/// Reported status of the most recent automatic-enrollment operation.
pub struct EnrollmentState {
  last_operation : Field[LastOperationType]
  last_operation_status : Field[OperationStatus]
  last_operation_time : Field[String]
}

///|
/// Non-secret automatic-enrollment metadata. EABKey, ChallengePassword, SCEP
/// configuration and all enrollment mutations remain outside this typed view.
pub struct CertificateEnrollment {
  resource : Resource
  acme : ACMEConfiguration
  csr_parameters : CSRParameters
  enabled : Field[Bool]
  enrollment_state : EnrollmentState
  enrollment_type : Field[EnrollmentProtocolType]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  renew_before_expiry_days : Field[UInt64]
  server_uri : Field[String]
  verify_certificate : Field[Bool]
}

///|
/// Decodes non-secret enrollment fields with Go scalar, pointer and nil defaults.
/// ServerURI is reported data and is never contacted by this decoder.
///
/// ```mbt check
/// test {
///   let enrollment = @moonredfish.parse_resource(
///     "/redfish/v1/CertificateService/CertificateEnrollments/acme",
///     {
///       "EnrollmentType": "ACME",
///       "RenewBeforeExpiryDays": 30,
///       "ACME": { "ChallengeType": "Http01", "EABKeyId": "synthetic-id" },
///       "CSRParameters": {
///         "CommonName": "host.example.invalid",
///         "KeyBitLength": 4096,
///       },
///     },
///   ).certificate_enrollment()
///   assert_eq(enrollment.enrollment_type.value(), Some("ACME"))
///   assert_eq(enrollment.acme.challenge_type.value(), Some("Http01"))
///   assert_eq(enrollment.acme.eab_key_id.value(), Some("synthetic-id"))
///   assert_eq(
///     enrollment.csr_parameters.common_name.value(),
///     Some("host.example.invalid"),
///   )
///   assert_eq(enrollment.csr_parameters.key_bit_length.value(), Some(4096L))
///   assert_eq(enrollment.renew_before_expiry_days.value(), Some(30UL))
///   assert_eq(enrollment.enabled.value(), Some(false))
///   assert_eq(@moonredfish.HTTP01ACMEChallengeType, "Http01")
///   assert_eq(@moonredfish.DNS01ACMEChallengeType, "Dns01")
///   assert_eq(@moonredfish.SCEPEnrollmentProtocolType, "SCEP")
///   assert_eq(@moonredfish.OEMEnrollmentProtocolType, "OEM")
///   assert_eq(@moonredfish.RenewLastOperationType, "Renew")
///   assert_eq(@moonredfish.UpdateAcmeEmailLastOperationType, "UpdateAcmeEmail")
///   assert_eq(@moonredfish.SuccessOperationStatus, "Success")
///   assert_eq(@moonredfish.FailedOperationStatus, "Failed")
///   assert_eq(@moonredfish.InProgressOperationStatus, "InProgress")
///   assert_eq(@moonredfish.UnknownOperationStatus, "Unknown")
/// }
/// ```
pub fn Resource::certificate_enrollment(
  self : Resource,
) -> CertificateEnrollment raise RedfishError {
  let state = model_object(self.json, "EnrollmentState")
  ignore(model_object(self.json, "Links"))
  {
    resource: self,
    acme: parse_acme_configuration(model_object(self.json, "ACME")),
    csr_parameters: parse_csr_parameters(
      model_object(self.json, "CSRParameters"),
    ),
    enabled: model_bool(self.json, "Enabled"),
    enrollment_state: {
      last_operation: model_string(state, "LastOperation"),
      last_operation_status: model_string(state, "LastOperationStatus"),
      last_operation_time: model_string(state, "LastOperationTime"),
    },
    enrollment_type: model_string(self.json, "EnrollmentType"),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    renew_before_expiry_days: model_optional(
      read_field(self.json, "RenewBeforeExpiryDays", model_unsigned),
    ),
    server_uri: model_string(self.json, "ServerURI"),
    verify_certificate: model_bool(self.json, "VerifyCertificate"),
  }
}

///|
/// Reads one enrollment without updating it or contacting its enrollment server.
pub async fn Client::get_certificate_enrollment(
  self : Client,
  path : String,
) -> CertificateEnrollment {
  self.read_service_resource(path).certificate_enrollment()
}

///|
/// Reads enrollment collection pages and members with partial per-URI failures.
pub async fn Client::list_referenced_certificate_enrollments(
  self : Client,
  path : String,
) -> TypedCollection[CertificateEnrollment] {
  self.read_typed_collection(path, Resource::certificate_enrollment)
}
