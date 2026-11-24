///|
test "certificate exposes odata context type and OEM metadata" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#CertificateService/Certificates/$entity",
    "@odata.type": "#Certificate.v1_11_0.Certificate",
    "Oem": { "Synthetic": true },
  }
  let certificate = @moonredfish.parse_resource(
    "/redfish/v1/Certificates/demo", raw,
  ).certificate()
  assert_eq(
    certificate.odata_context.value(),
    Some("/redfish/v1/$metadata#CertificateService/Certificates/$entity"),
  )
  assert_eq(
    certificate.odata_type.value(),
    Some("#Certificate.v1_11_0.Certificate"),
  )
  assert_eq(certificate.oem.value(), Some({ "Synthetic": true }))
  assert_eq(certificate.resource.json, raw)
  assert_eq(certificate.resource.raw_data(), b"")
}

///|
async test "certificate raw data preserves exact response bytes" {
  let body = "{\"Id\":\"Certificate\",\"CertificateString\":\"synthetic\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let certificate = client.get_certificate(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    assert_eq(certificate.resource.raw_data(), @utf8.encode(body))
    assert_eq(certificate.resource.json, @json.parse(body))
  })
}

///|
test "certificate type usage and key usage constants match the reference" {
  assert_eq(
    [
      @moonredfish.PEMCertificateType,
      @moonredfish.PEMchainCertificateType,
      @moonredfish.PKCS7CertificateType,
      @moonredfish.PKCS12CertificateType,
    ],
    ["PEM", "PEMchain", "PKCS7", "PKCS12"],
  )
  assert_eq(
    [
      @moonredfish.UserCertificateUsageType,
      @moonredfish.WebCertificateUsageType,
      @moonredfish.SSHCertificateUsageType,
      @moonredfish.DeviceCertificateUsageType,
      @moonredfish.PlatformCertificateUsageType,
      @moonredfish.BIOSCertificateUsageType,
      @moonredfish.IDevIDCertificateUsageType,
      @moonredfish.LDevIDCertificateUsageType,
      @moonredfish.IAKCertificateUsageType,
      @moonredfish.LAKCertificateUsageType,
      @moonredfish.EKCertificateUsageType,
    ],
    [
      "User", "Web", "SSH", "Device", "Platform", "BIOS", "IDevID", "LDevID", "IAK",
      "LAK", "EK",
    ],
  )
  assert_eq(
    [
      @moonredfish.DigitalSignatureKeyUsage,
      @moonredfish.NonRepudiationKeyUsage,
      @moonredfish.KeyEnciphermentKeyUsage,
      @moonredfish.DataEnciphermentKeyUsage,
      @moonredfish.KeyAgreementKeyUsage,
      @moonredfish.KeyCertSignKeyUsage,
      @moonredfish.CRLSigningKeyUsage,
      @moonredfish.EncipherOnlyKeyUsage,
      @moonredfish.DecipherOnlyKeyUsage,
      @moonredfish.ServerAuthenticationKeyUsage,
      @moonredfish.ClientAuthenticationKeyUsage,
      @moonredfish.CodeSigningKeyUsage,
      @moonredfish.EmailProtectionKeyUsage,
      @moonredfish.TimestampingKeyUsage,
      @moonredfish.OCSPSigningKeyUsage,
    ],
    [
      "DigitalSignature", "NonRepudiation", "KeyEncipherment", "DataEncipherment",
      "KeyAgreement", "KeyCertSign", "CRLSigning", "EncipherOnly", "DecipherOnly",
      "ServerAuthentication", "ClientAuthentication", "CodeSigning", "EmailProtection",
      "Timestamping", "OCSPSigning",
    ],
  )
}
