///|
/// Non-secret ACME enrollment settings. EABKey is deliberately not exposed;
/// EABKeyID is only its reported identifier, not key material.
pub struct ACMEConfiguration {
  challenge_type : Field[ACMEChallengeType]
  eab_key_id : Field[String]
  email : Field[String]
}

///|
/// Reported CSR metadata without ChallengePassword or request submission.
pub struct CSRParameters {
  alternative_names : Field[Array[String]]
  city : Field[String]
  common_name : Field[String]
  contact_person : Field[String]
  country : Field[String]
  email : Field[String]
  given_name : Field[String]
  initials : Field[String]
  key_bit_length : Field[Int64]
  key_curve_id : Field[String]
  key_pair_algorithm : Field[String]
  key_usage : Field[Array[KeyUsage]]
  organization : Field[String]
  organizational_unit : Field[String]
  state : Field[String]
  surname : Field[String]
  unstructured_name : Field[String]
}

///|
fn parse_acme_configuration(
  value : Json,
) -> ACMEConfiguration raise RedfishError {
  {
    challenge_type: model_string(value, "ChallengeType"),
    eab_key_id: model_string(value, "EABKeyId"),
    email: model_string(value, "Email"),
  }
}

///|
fn parse_csr_parameters(value : Json) -> CSRParameters raise RedfishError {
  {
    alternative_names: model_strings(value, "AlternativeNames"),
    city: model_string(value, "City"),
    common_name: model_string(value, "CommonName"),
    contact_person: model_string(value, "ContactPerson"),
    country: model_string(value, "Country"),
    email: model_string(value, "Email"),
    given_name: model_string(value, "GivenName"),
    initials: model_string(value, "Initials"),
    key_bit_length: model_optional(
      read_field(value, "KeyBitLength", model_integer),
    ),
    key_curve_id: model_string(value, "KeyCurveId"),
    key_pair_algorithm: model_string(value, "KeyPairAlgorithm"),
    key_usage: model_strings(value, "KeyUsage"),
    organization: model_string(value, "Organization"),
    organizational_unit: model_string(value, "OrganizationalUnit"),
    state: model_string(value, "State"),
    surname: model_string(value, "Surname"),
    unstructured_name: model_string(value, "UnstructuredName"),
  }
}
