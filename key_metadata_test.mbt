///|
async test "key metadata and raw response bytes are retained" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#Key.Key",
    "@odata.type": "#Key.v1_4_1.Key",
    "Oem": { "Synthetic": true },
  }
  let key = @moonredfish.parse_resource("/redfish/v1/Keys/demo", raw).key()
  assert_eq(key.odata_context.value(), Some("/redfish/v1/$metadata#Key.Key"))
  assert_eq(key.odata_type.value(), Some("#Key.v1_4_1.Key"))
  assert_eq(key.oem.value(), Some({ "Synthetic": true }))
  assert_eq(key.resource.json, raw)
  assert_eq(key.resource.raw_data(), b"")
  let body = "{\"Id\":\"demo\",\"@odata.type\":\"#Key.v1_4_1.Key\",\"KeyString\":\"synthetic\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let key = client.get_key("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(key.resource.raw_data(), @utf8.encode(body))
    assert_eq(key.odata_type.value(), Some("#Key.v1_4_1.Key"))
  })
}

///|
test "key enum domain constants match the pinned reference" {
  assert_eq(
    [
      @moonredfish.NISTP256ECDSACurveType,
      @moonredfish.NISTP384ECDSACurveType,
      @moonredfish.NISTP521ECDSACurveType,
      @moonredfish.NISTK163ECDSACurveType,
      @moonredfish.NISTP192ECDSACurveType,
      @moonredfish.NISTP224ECDSACurveType,
      @moonredfish.NISTK233ECDSACurveType,
      @moonredfish.NISTB233ECDSACurveType,
      @moonredfish.NISTK283ECDSACurveType,
      @moonredfish.NISTK409ECDSACurveType,
      @moonredfish.NISTB409ECDSACurveType,
      @moonredfish.NISTT571ECDSACurveType,
    ],
    [
      "NISTP256", "NISTP384", "NISTP521", "NISTK163", "NISTP192", "NISTP224", "NISTK233",
      "NISTB233", "NISTK283", "NISTK409", "NISTB409", "NISTT571",
    ],
  )
  assert_eq([@moonredfish.NVMeoFKeyType, @moonredfish.SSHKeyType], [
    "NVMeoF", "SSH",
  ])
  assert_eq(
    [
      @moonredfish.RSASSHAlgoKeyType,
      @moonredfish.DSASSHAlgoKeyType,
      @moonredfish.ECDSASSHAlgoKeyType,
      @moonredfish.Ed25519SSHAlgoKeyType,
    ],
    ["RSA", "DSA", "ECDSA", "Ed25519"],
  )
  assert_eq(
    [
      @moonredfish.SHA256NVMeoFSecureHashType,
      @moonredfish.SHA384NVMeoFSecureHashType,
      @moonredfish.SHA512NVMeoFSecureHashType,
    ],
    ["SHA256", "SHA384", "SHA512"],
  )
  assert_eq(
    [
      @moonredfish.DHHCNVMeoFSecurityProtocolType,
      @moonredfish.TLSPSKNVMeoFSecurityProtocolType,
      @moonredfish.OEMNVMeoFSecurityProtocolType,
    ],
    ["DHHC", "TLS_PSK", "OEM"],
  )
}
