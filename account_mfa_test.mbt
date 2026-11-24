///|
test "AccountService MFA missing and null settings use Go defaults" {
  for
    raw in (
      [
        {},
        { "MultiFactorAuth": null },
        {
          "MultiFactorAuth": {
            "ClientCertificate": {
              "CertificateMappingAttribute": null,
              "RespondToUnauthenticatedClients": null,
            },
            "GoogleAuthenticator": null,
            "MicrosoftAuthenticator": {
              "Enabled": null,
              "SecretKey": null,
              "SecretKeySet": null,
            },
            "OneTimePasscode": null,
            "SecurID": {
              "ClientId": null,
              "ClientSecret": null,
              "ServerURI": null,
            },
            "TimeBasedOneTimePassword": {
              "Enabled": null,
              "TimeStepSeconds": null,
            },
          },
        },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    assert_eq(service.resource.json, raw)
    let mfa = service.multi_factor_auth
    assert_eq(
      mfa.client_certificate.certificate_mapping_attribute.value(),
      Some(""),
    )
    assert_eq(mfa.client_certificate.enabled.value(), Some(false))
    assert_eq(
      mfa.client_certificate.respond_to_unauthenticated_clients.value(),
      Some(false),
    )
    assert_eq(mfa.google_authenticator.enabled.value(), Some(false))
    assert_eq(mfa.google_authenticator.secret_key_set.value(), Some(false))
    assert_eq(mfa.microsoft_authenticator.enabled.value(), Some(false))
    assert_eq(mfa.microsoft_authenticator.secret_key_set.value(), Some(false))
    assert_eq(mfa.one_time_passcode.enabled.value(), Some(false))
    assert_eq(mfa.secur_id.client_id.value(), Some(""))
    assert_eq(mfa.secur_id.client_secret_set.value(), Some(false))
    assert_eq(mfa.secur_id.enabled.value(), Some(false))
    assert_eq(mfa.secur_id.server_uri.value(), Some(""))
    assert_eq(mfa.time_based_one_time_password.enabled.value(), Some(false))
    assert_true(mfa.time_based_one_time_password.time_step_seconds is Null)
  }
}

///|
async test "inline AccountService decodes independent MFA settings without GET" {
  let c = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let root = @moonredfish.parse_resource("/redfish/v1/", {
    "AccountService": {
      "Id": "InlineAccounts",
      "ServiceEnabled": true,
      "MultiFactorAuth": {
        "ClientCertificate": {
          "CertificateMappingAttribute": "CommonName",
          "Enabled": true,
          "RespondToUnauthenticatedClients": true,
          "Certificates": null,
        },
        "GoogleAuthenticator": { "Enabled": true, "SecretKeySet": false },
        "MicrosoftAuthenticator": { "Enabled": false, "SecretKeySet": true },
        "OneTimePasscode": { "Enabled": true },
        "SecurID": {
          "ClientId": "synthetic-client",
          "ClientSecretSet": true,
          "Enabled": true,
          "ServerURI": "https://securid.invalid",
          "Certificates": { "@odata.id": "", "href": "" },
        },
        "TimeBasedOneTimePassword": { "Enabled": true, "TimeStepSeconds": 0 },
      },
    },
  })
  guard c.account_service(root) is Value(resource) else {
    fail("missing inline AccountService")
  }
  let view = resource.account_service()
  assert_eq(view.resource.uri, "")
  let mfa = view.multi_factor_auth
  assert_eq(
    mfa.client_certificate.certificate_mapping_attribute.value(),
    Some("CommonName"),
  )
  assert_eq(mfa.client_certificate.enabled.value(), Some(true))
  assert_eq(
    mfa.client_certificate.respond_to_unauthenticated_clients.value(),
    Some(true),
  )
  assert_eq(mfa.google_authenticator.enabled.value(), Some(true))
  assert_eq(mfa.google_authenticator.secret_key_set.value(), Some(false))
  assert_eq(mfa.microsoft_authenticator.enabled.value(), Some(false))
  assert_eq(mfa.microsoft_authenticator.secret_key_set.value(), Some(true))
  assert_eq(mfa.one_time_passcode.enabled.value(), Some(true))
  assert_eq(mfa.secur_id.client_id.value(), Some("synthetic-client"))
  assert_eq(mfa.secur_id.client_secret_set.value(), Some(true))
  assert_eq(mfa.secur_id.enabled.value(), Some(true))
  assert_eq(mfa.secur_id.server_uri.value(), Some("https://securid.invalid"))
  assert_eq(mfa.time_based_one_time_password.enabled.value(), Some(true))
  assert_eq(
    mfa.time_based_one_time_password.time_step_seconds.value(),
    Some(0UL),
  )
  let ca = mfa.client_certificate.certificates(c)
  let rsa = mfa.secur_id.certificates(c)
  assert_true(ca.items is Null && ca.failures.is_empty())
  assert_true(rsa.items is Null && rsa.failures.is_empty())
  assert_true(c.account_service(root) is Null)
}

///|
test "MFA merges case variants in order without changing Resource.json" {
  let raw = @json.parse(
    (
      #|{"multifactorauth":{"googleauthenticator":{"enabled":true},"timebasedonetimepassword":{"timestepSeconds":45},"clientcertificate":{"enabled":true}},"MultiFactorAuth":{"GoogleAuthenticator":{"Enabled":null,"secretKeyſet":true},"TimeBasedOneTimePassword":{"TimeStepSeconds":null},"ClientCertificate":{"CertificateMappingAttribute":"CommonName"}}}
    ),
  )
  let view = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
  let mfa = view.multi_factor_auth
  assert_eq(view.resource.json, raw)
  assert_true(
    raw is { "multifactorauth": Object(_), "MultiFactorAuth": Object(_), .. },
  )
  assert_eq(mfa.google_authenticator.enabled.value(), Some(true))
  assert_eq(mfa.google_authenticator.secret_key_set.value(), Some(true))
  assert_true(mfa.time_based_one_time_password.time_step_seconds is Null)
  assert_eq(mfa.client_certificate.enabled.value(), Some(false))
  assert_eq(
    mfa.client_certificate.certificate_mapping_attribute.value(),
    Some("CommonName"),
  )
}
