///|
test "key policy exposes all read fields and remaining enum constants" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#KeyPolicy.KeyPolicy",
    "@odata.type": "#KeyPolicy.v1_0_1.KeyPolicy",
    "Oem": { "Synthetic": true },
    "IsDefault": true,
    "KeyPolicyType": "NVMeoF",
    "NVMeoF": {
      "CipherSuiteAllowList": [
        "TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_AES_128_GCM_SHA256",
      ],
      "DHGroupAllowList": [
        "FFDHE2048", "FFDHE3072", "FFDHE4096", "FFDHE6144", "FFDHE8192",
      ],
      "OEMSecurityProtocolAllowList": ["vendor", null, "vendor"],
      "SecureHashAllowList": ["SHA256", "SHA512"],
      "SecurityProtocolAllowList": ["DHHC", "TLS_PSK", "OEM"],
      "SecurityTransportAllowList": ["TLSv2", "TLSv3"],
    },
  }
  let policy = @moonredfish.parse_resource(
    "/redfish/v1/KeyPolicies/default", raw,
  ).key_policy()
  assert_eq(policy.resource.json, raw)
  assert_eq(policy.is_default.value(), Some(true))
  assert_eq(policy.key_policy_type.value(), Some("NVMeoF"))
  assert_eq(
    policy.odata_context.value(),
    Some("/redfish/v1/$metadata#KeyPolicy.KeyPolicy"),
  )
  assert_eq(policy.odata_type.value(), Some("#KeyPolicy.v1_0_1.KeyPolicy"))
  assert_eq(policy.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    policy.nvmeof.cipher_suite_allow_list.value(),
    Some([
      "TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_AES_128_GCM_SHA256",
    ]),
  )
  assert_eq(
    policy.nvmeof.dh_group_allow_list.value(),
    Some(["FFDHE2048", "FFDHE3072", "FFDHE4096", "FFDHE6144", "FFDHE8192"]),
  )
  assert_eq(
    policy.nvmeof.oem_security_protocol_allow_list.value(),
    Some(["vendor", "", "vendor"]),
  )
  assert_eq(
    policy.nvmeof.secure_hash_allow_list.value(),
    Some(["SHA256", "SHA512"]),
  )
  assert_eq(
    policy.nvmeof.security_protocol_allow_list.value(),
    Some(["DHHC", "TLS_PSK", "OEM"]),
  )
  assert_eq(
    policy.nvmeof.security_transport_allow_list.value(),
    Some(["TLSv2", "TLSv3"]),
  )
  assert_eq(@moonredfish.NVMeoFKeyPolicyType, "NVMeoF")
  assert_eq(
    [
      @moonredfish.TLSAES128GCMSHA256NVMeoFCipherSuiteType,
      @moonredfish.TLSAES256GCMSHA384NVMeoFCipherSuiteType,
    ],
    ["TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384"],
  )
  assert_eq(
    [
      @moonredfish.FFDHE2048NVMeoFDHGroupType,
      @moonredfish.FFDHE3072NVMeoFDHGroupType,
      @moonredfish.FFDHE4096NVMeoFDHGroupType,
      @moonredfish.FFDHE6144NVMeoFDHGroupType,
      @moonredfish.FFDHE8192NVMeoFDHGroupType,
    ],
    ["FFDHE2048", "FFDHE3072", "FFDHE4096", "FFDHE6144", "FFDHE8192"],
  )
  assert_eq(
    [
      @moonredfish.TLSv2NVMeoFSecurityTransportType,
      @moonredfish.TLSv3NVMeoFSecurityTransportType,
    ],
    ["TLSv2", "TLSv3"],
  )
}

///|
test "key policy defaults empty lists null members and malformed fields" {
  for
    raw in (
      [
        {},
        { "IsDefault": null, "KeyPolicyType": null, "NVMeoF": null },
        {
          "NVMeoF": {
            "CipherSuiteAllowList": null,
            "DHGroupAllowList": null,
            "OEMSecurityProtocolAllowList": null,
            "SecureHashAllowList": null,
            "SecurityProtocolAllowList": null,
            "SecurityTransportAllowList": null,
          },
        },
      ] : Array[Json]) {
    let policy = @moonredfish.parse_resource(
      "/redfish/v1/KeyPolicies/default", raw,
    ).key_policy()
    assert_eq(policy.is_default.value(), Some(false))
    assert_eq(policy.key_policy_type.value(), Some(""))
    assert_true(policy.nvmeof.cipher_suite_allow_list is Null)
    assert_true(policy.nvmeof.dh_group_allow_list is Null)
    assert_true(policy.nvmeof.oem_security_protocol_allow_list is Null)
    assert_true(policy.nvmeof.secure_hash_allow_list is Null)
    assert_true(policy.nvmeof.security_protocol_allow_list is Null)
    assert_true(policy.nvmeof.security_transport_allow_list is Null)
  }
  let empty = @moonredfish.parse_resource("/redfish/v1/KeyPolicies/default", {
    "NVMeoF": {
      "CipherSuiteAllowList": [],
      "DHGroupAllowList": [],
      "OEMSecurityProtocolAllowList": [],
      "SecureHashAllowList": [],
      "SecurityProtocolAllowList": [],
      "SecurityTransportAllowList": [],
    },
  }).key_policy()
  assert_eq(empty.nvmeof.cipher_suite_allow_list.value(), Some([]))
  assert_eq(empty.nvmeof.dh_group_allow_list.value(), Some([]))
  assert_eq(empty.nvmeof.oem_security_protocol_allow_list.value(), Some([]))
  assert_eq(empty.nvmeof.secure_hash_allow_list.value(), Some([]))
  assert_eq(empty.nvmeof.security_protocol_allow_list.value(), Some([]))
  assert_eq(empty.nvmeof.security_transport_allow_list.value(), Some([]))
  let nulls = @moonredfish.parse_resource("/redfish/v1/KeyPolicies/default", {
    "NVMeoF": {
      "CipherSuiteAllowList": [null],
      "DHGroupAllowList": [null],
      "OEMSecurityProtocolAllowList": [null],
      "SecureHashAllowList": [null],
      "SecurityProtocolAllowList": [null],
      "SecurityTransportAllowList": [null],
    },
  }).key_policy()
  assert_eq(nulls.nvmeof.cipher_suite_allow_list.value(), Some([""]))
  assert_eq(nulls.nvmeof.dh_group_allow_list.value(), Some([""]))
  assert_eq(nulls.nvmeof.oem_security_protocol_allow_list.value(), Some([""]))
  assert_eq(nulls.nvmeof.secure_hash_allow_list.value(), Some([""]))
  assert_eq(nulls.nvmeof.security_protocol_allow_list.value(), Some([""]))
  assert_eq(nulls.nvmeof.security_transport_allow_list.value(), Some([""]))
  let invalid : Array[Json] = [
    { "IsDefault": "true" },
    { "KeyPolicyType": 1 },
    { "NVMeoF": true },
    { "NVMeoF": { "CipherSuiteAllowList": [false] } },
  ]
  for
    field in [
      "DHGroupAllowList", "OEMSecurityProtocolAllowList", "SecureHashAllowList",
      "SecurityProtocolAllowList", "SecurityTransportAllowList",
    ] {
    let nested : Map[String, Json] = Map([])
    nested[field] = 1
    invalid.push({ "NVMeoF": @json.to_json(nested) })
  }
  for raw in invalid {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/KeyPolicies/default", raw).key_policy(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
async test "key policy direct and collection reads preserve bytes and limits" {
  let body = "{\"Id\":\"default\",\"@odata.type\":\"#KeyPolicy.v1_0_1.KeyPolicy\",\"IsDefault\":true}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let policy = client.get_key_policy("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(policy.is_default.value(), Some(true))
    assert_eq(policy.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"IsDefault\":true}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_key_policys(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else { fail("expected inline policy") }
      assert_eq(items.length(), 1)
      assert_eq(items[0].resource.id, Some("inline"))
      assert_eq(items[0].is_default.value(), Some(true))
      assert_true(result.failures.is_empty())
    },
  )
  let oversized = "{\"Oem\":{\"synthetic\":\"this key policy response exceeds the selected total byte budget\"}}"
  with_account_service_response(oversized, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(
      endpoint,
      allow_loopback_http=true,
      max_total_response_bytes=64,
    )
    assert_true(
      try {
        ignore(client.get_key_policy("/redfish/v1/AccountServiceBudgetTest"))
        false
      } catch {
        @moonredfish.TotalResponseTooLarge => true
        _ => false
      },
    )
  })
}
