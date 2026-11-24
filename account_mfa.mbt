///|
/// AccountService's reported multi-factor settings. Missing or null settings
/// use GoFish's zero values. Secret values are outside this typed view.
pub struct MultiFactorAuth {
  client_certificate : ClientCertificate
  google_authenticator : AuthenticatorSettings
  microsoft_authenticator : AuthenticatorSettings
  one_time_passcode : OneTimePasscode
  secur_id : SecurID
  time_based_one_time_password : TimeBasedOneTimePassword
}

///|
pub struct ClientCertificate {
  certificate_mapping_attribute : Field[String]
  enabled : Field[Bool]
  respond_to_unauthenticated_clients : Field[Bool]
  priv certificate_collection : String
}

///|
/// Shared read view for Google and Microsoft Authenticator. The flag is the
/// reported SecretKeySet value.
pub struct AuthenticatorSettings {
  enabled : Field[Bool]
  secret_key_set : Field[Bool]
}

///|
pub struct OneTimePasscode {
  enabled : Field[Bool]
}

///|
/// Reported RSA SecurID settings. ServerURI is metadata.
pub struct SecurID {
  client_id : Field[String]
  client_secret_set : Field[Bool]
  enabled : Field[Bool]
  server_uri : Field[String]
  priv certificate_collection : String
}

///|
pub struct TimeBasedOneTimePassword {
  enabled : Field[Bool]
  time_step_seconds : Field[UInt64]
}

///|
priv struct MFAFields {
  entries : Array[(String, Json)]
}

///|
// The selected names are ASCII. Go's simple case fold also matches Kelvin
// sign and long s to ASCII k and s.
fn mfa_fold_name(name : String) -> String {
  let folded = StringBuilder()
  for c in name {
    folded.write_char(
      match c {
        'K' => 'k'
        'ſ' => 's'
        _ => c.to_ascii_lowercase()
      },
    )
  }
  folded.to_string()
}

///|
fn MFAFields::append_object(
  self : MFAFields,
  json : Json,
) -> Unit raise RedfishError {
  match json {
    Null => ()
    Object(fields) =>
      for name, value in fields {
        self.entries.push((mfa_fold_name(name), value))
      }
    _ => raise InvalidResponse("expected MFA object")
  }
}

///|
fn MFAFields::merged(
  self : MFAFields,
  name : String,
) -> MFAFields raise RedfishError {
  let group : MFAFields = { entries: [], }
  for (key, value) in self.entries {
    if key == name {
      group.append_object(value)
    }
  }
  group
}

///|
// Each ClientCertificate and SecurID unmarshal starts with a fresh struct.
fn[T] MFAFields::replaced(
  self : MFAFields,
  name : String,
  decode : (MFAFields) -> T raise RedfishError,
) -> T raise RedfishError {
  let mut result = None
  for (key, value) in self.entries {
    if key == name {
      let group : MFAFields = { entries: [], }
      group.append_object(value)
      result = Some(decode(group))
    }
  }
  match result {
    Some(group) => group
    None => decode({ entries: [], })
  }
}

///|
fn[T] MFAFields::scalar(
  self : MFAFields,
  name : String,
  zero : T,
  decode : (Json) -> T raise RedfishError,
) -> Field[T] raise RedfishError {
  let mut result = zero
  for (key, value) in self.entries {
    if key == name && !(value is Null) {
      result = decode(value)
    }
  }
  Value(result)
}

///|
fn MFAFields::certificates_link(self : MFAFields) -> String {
  let mut path = ""
  for (name, value) in self.entries {
    if name == "certificates" {
      let mut uri = ""
      let mut href = ""
      // GoFish Link keeps string fields and ignores type errors in the link.
      if value is Object(fields) {
        for key, candidate in fields {
          if candidate is String(text) {
            match mfa_fold_name(key) {
              "@odata.id" => uri = text
              "href" => href = text
              _ => ()
            }
          }
        }
      }
      path = if uri == "" { href } else { uri }
    }
  }
  path
}

///|
fn parse_authenticator_settings(
  fields : MFAFields,
) -> AuthenticatorSettings raise RedfishError {
  {
    enabled: fields.scalar("enabled", false, bool_value),
    secret_key_set: fields.scalar("secretkeyset", false, bool_value),
  }
}

///|
fn parse_mfa_client_certificate(
  fields : MFAFields,
) -> ClientCertificate raise RedfishError {
  {
    certificate_mapping_attribute: fields.scalar(
      "certificatemappingattribute", "", string_value,
    ),
    enabled: fields.scalar("enabled", false, bool_value),
    respond_to_unauthenticated_clients: fields.scalar(
      "respondtounauthenticatedclients", false, bool_value,
    ),
    certificate_collection: fields.certificates_link(),
  }
}

///|
fn parse_mfa_secur_id(fields : MFAFields) -> SecurID raise RedfishError {
  {
    client_id: fields.scalar("clientid", "", string_value),
    client_secret_set: fields.scalar("clientsecretset", false, bool_value),
    enabled: fields.scalar("enabled", false, bool_value),
    server_uri: fields.scalar("serveruri", "", string_value),
    certificate_collection: fields.certificates_link(),
  }
}

///|
fn parse_multi_factor_auth(
  account : Json,
) -> MultiFactorAuth raise RedfishError {
  let root : MFAFields = { entries: [], }
  root.append_object(account)
  let mfa = root.merged("multifactorauth")
  let totp = mfa.merged("timebasedonetimepassword")
  let mut time_step : Field[UInt64] = Null
  for (name, value) in totp.entries {
    if name == "timestepseconds" {
      time_step = if value is Null {
        Null
      } else {
        Value(model_unsigned(value))
      }
    }
  }
  {
    client_certificate: mfa.replaced(
      "clientcertificate", parse_mfa_client_certificate,
    ),
    google_authenticator: parse_authenticator_settings(
      mfa.merged("googleauthenticator"),
    ),
    microsoft_authenticator: parse_authenticator_settings(
      mfa.merged("microsoftauthenticator"),
    ),
    one_time_passcode: {
      enabled: mfa
      .merged("onetimepasscode")
      .scalar("enabled", false, bool_value),
    },
    secur_id: mfa.replaced("securid", parse_mfa_secur_id),
    time_based_one_time_password: {
      enabled: totp.scalar("enabled", false, bool_value),
      time_step_seconds: time_step,
    },
  }
}

///|
/// Reads the advertised client-authentication CA certificate collection.
/// A nil link yields Null items; successful items and per-URI failures may coexist.
pub async fn ClientCertificate::certificates(
  self : ClientCertificate,
  client : Client,
) -> TypedCollection[Certificate] {
  client.list_referenced_certificates(self.certificate_collection)
}

///|
/// Reads the advertised RSA SecurID certificate collection on the Redfish client.
pub async fn SecurID::certificates(
  self : SecurID,
  client : Client,
) -> TypedCollection[Certificate] {
  client.list_referenced_certificates(self.certificate_collection)
}
