///|
fn mfa_certificate_json(item : @moonredfish.Certificate) -> Json {
  { "uri": @json.to_json(item.resource.uri), "id": optional(item.resource.id) }
}

///|
async fn account_mfa_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountMFAReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("MFA manifest")
  }
  let results : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Inline": inline, .. } else {
      fail("MFA case")
    }
    results[id] = try {
      let account = if inline is True {
        guard c.account_service(c.get(uri)) is Value(resource) else {
          fail("inline account service")
        }
        assert_eq(resource.uri, "")
        resource.account_service()
      } else {
        c.get_account_service(uri)
      }
      let mfa = account.multi_factor_auth
      let ca = mfa.client_certificate
      let rsa = mfa.secur_id
      let totp = mfa.time_based_one_time_password
      {
        "ok": true,
        "error": "",
        "value": {
          "ClientCertificate": {
            "CertificateMappingAttribute": parity_value(
              ca.certificate_mapping_attribute,
            ),
            "Enabled": parity_value(ca.enabled),
            "RespondToUnauthenticatedClients": parity_value(
              ca.respond_to_unauthenticated_clients,
            ),
            "Certificates": typed_collection_json(
              ca.certificates(c),
              mfa_certificate_json,
            ),
          },
          "GoogleAuthenticator": {
            "Enabled": parity_value(mfa.google_authenticator.enabled),
            "SecretKeySet": parity_value(
              mfa.google_authenticator.secret_key_set,
            ),
          },
          "MicrosoftAuthenticator": {
            "Enabled": parity_value(mfa.microsoft_authenticator.enabled),
            "SecretKeySet": parity_value(
              mfa.microsoft_authenticator.secret_key_set,
            ),
          },
          "OneTimePasscode": {
            "Enabled": parity_value(mfa.one_time_passcode.enabled),
          },
          "SecurID": {
            "ClientId": parity_value(rsa.client_id),
            "ClientSecretSet": parity_value(rsa.client_secret_set),
            "Enabled": parity_value(rsa.enabled),
            "ServerURI": parity_value(rsa.server_uri),
            "Certificates": typed_collection_json(
              rsa.certificates(c),
              mfa_certificate_json,
            ),
          },
          "TimeBasedOneTimePassword": {
            "Enabled": parity_value(totp.enabled),
            "TimeStepSeconds": policy_unsigned_json(totp.time_step_seconds),
          },
        },
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      _ => fail("unexpected MFA read error")
    }
  }
  { "cases": @json.to_json(results) }
}
