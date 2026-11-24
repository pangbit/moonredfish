///|
/// NVMe-oF policy allow lists. Empty arrays and nil arrays remain distinct.
pub struct NVMeoF {
  cipher_suite_allow_list : Field[Array[NVMeoFCipherSuiteType]]
  dh_group_allow_list : Field[Array[NVMeoFDHGroupType]]
  oem_security_protocol_allow_list : Field[Array[String]]
  secure_hash_allow_list : Field[Array[NVMeoFSecureHashType]]
  security_protocol_allow_list : Field[Array[NVMeoFSecurityProtocolType]]
  security_transport_allow_list : Field[Array[NVMeoFSecurityTransportType]]
}

///|
/// Reported key-policy metadata. IsDefault is read-only and never applied.
pub struct KeyPolicy {
  resource : Resource
  is_default : Field[Bool]
  key_policy_type : Field[KeyPolicyType]
  nvmeof : NVMeoF
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
}

///|
/// Decodes the pinned KeyPolicy read model without updating the default policy.
///
/// ```mbt check
/// test {
///   let policy = @moonredfish.parse_resource(
///     "/redfish/v1/KeyService/NVMeoFKeyPolicies/default",
///     {
///       "IsDefault": true,
///       "KeyPolicyType": "NVMeoF",
///       "NVMeoF": {
///         "CipherSuiteAllowList": ["TLS_AES_128_GCM_SHA256"],
///         "DHGroupAllowList": ["FFDHE2048"],
///         "SecurityTransportAllowList": ["TLSv3"],
///       },
///     },
///   ).key_policy()
///   assert_eq(policy.is_default.value(), Some(true))
///   assert_eq(
///     policy.key_policy_type.value(),
///     Some(@moonredfish.NVMeoFKeyPolicyType),
///   )
///   assert_eq(
///     policy.nvmeof.cipher_suite_allow_list.value(),
///     Some([@moonredfish.TLSAES128GCMSHA256NVMeoFCipherSuiteType]),
///   )
///   assert_eq(
///     policy.nvmeof.dh_group_allow_list.value(),
///     Some([@moonredfish.FFDHE2048NVMeoFDHGroupType]),
///   )
///   assert_eq(
///     policy.nvmeof.security_transport_allow_list.value(),
///     Some([@moonredfish.TLSv3NVMeoFSecurityTransportType]),
///   )
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_key_policy(uri))
///     ignore(client.list_referenced_key_policys(uri).failures)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::key_policy(self : Resource) -> KeyPolicy raise RedfishError {
  let nvmeof = model_object(self.json, "NVMeoF")
  {
    resource: self,
    is_default: model_bool(self.json, "IsDefault"),
    key_policy_type: model_string(self.json, "KeyPolicyType"),
    nvmeof: {
      cipher_suite_allow_list: model_strings(nvmeof, "CipherSuiteAllowList"),
      dh_group_allow_list: model_strings(nvmeof, "DHGroupAllowList"),
      oem_security_protocol_allow_list: model_strings(
        nvmeof, "OEMSecurityProtocolAllowList",
      ),
      secure_hash_allow_list: model_strings(nvmeof, "SecureHashAllowList"),
      security_protocol_allow_list: model_strings(
        nvmeof, "SecurityProtocolAllowList",
      ),
      security_transport_allow_list: model_strings(
        nvmeof, "SecurityTransportAllowList",
      ),
    },
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
  }
}

///|
/// Reads one policy with existing byte, operation, path and transport limits.
pub async fn Client::get_key_policy(self : Client, path : String) -> KeyPolicy {
  self.read_service_resource(path).key_policy()
}

///|
/// Uses the pinned ListReferencedKeyPolicys spelling and shared collection reader.
pub async fn Client::list_referenced_key_policys(
  self : Client,
  path : String,
) -> TypedCollection[KeyPolicy] {
  self.read_typed_collection(path, Resource::key_policy)
}
