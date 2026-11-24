///|
/// Reported key data. KeyString is returned unchanged and can contain sensitive material.
/// Reading a key does not parse, derive, install or use it for authentication.
pub struct Key {
  resource : Resource
  key_string : Field[String]
  key_type : Field[KeyType]
  user_description : Field[String]
  nvmeof : KeyNVMeoF
  ssh : SSHKey
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
}

///|
pub struct KeyNVMeoF {
  host_key_id : Field[String]
  nqn : Field[String]
  oem_security_protocol_type : Field[String]
  secure_hash_allow_list : Field[Array[NVMeoFSecureHashType]]
  security_protocol_type : Field[NVMeoFSecurityProtocolType]
}

///|
pub struct SSHKey {
  comment : Field[String]
  fingerprint : Field[String]
  remote_server_host_name : Field[String]
}

///|
/// Decodes the Key, KeyNVMeoF and SSHType data properties of GoFish v0.27.0.
/// Scalars and nested structs use Go zero values; a nil string slice is Field::Null.
/// Resource.json retains original presence and unselected data.
///
/// ```mbt check
/// test {
///   let key = @moonredfish.parse_resource("/redfish/v1/Keys/demo", {
///     "@odata.type": "#Key.v1_4_1.Key",
///     "KeyType": "NVMeoF",
///     "Oem": { "Synthetic": true },
///     "NVMeoF": {
///       "SecureHashAllowList": ["SHA256"],
///       "SecurityProtocolType": "DHHC",
///     },
///   }).key()
///   assert_eq(key.odata_type.value(), Some("#Key.v1_4_1.Key"))
///   assert_eq(key.oem.value(), Some({ "Synthetic": true }))
///   assert_eq(key.key_type.value(), Some(@moonredfish.NVMeoFKeyType))
///   assert_eq(
///     key.nvmeof.secure_hash_allow_list.value(),
///     Some([@moonredfish.SHA256NVMeoFSecureHashType]),
///   )
///   assert_eq(
///     key.nvmeof.security_protocol_type.value(),
///     Some(@moonredfish.DHHCNVMeoFSecurityProtocolType),
///   )
///   assert_eq(@moonredfish.Ed25519SSHAlgoKeyType, "Ed25519")
///   assert_eq(@moonredfish.NISTP256ECDSACurveType, "NISTP256")
/// }
/// ```
pub fn Resource::key(self : Resource) -> Key raise RedfishError {
  let nvmeof = model_object(self.json, "NVMeoF")
  let ssh = model_object(self.json, "SSH")
  {
    resource: self,
    key_string: model_string(self.json, "KeyString"),
    key_type: model_string(self.json, "KeyType"),
    user_description: model_string(self.json, "UserDescription"),
    nvmeof: {
      host_key_id: model_string(nvmeof, "HostKeyId"),
      nqn: model_string(nvmeof, "NQN"),
      oem_security_protocol_type: model_string(
        nvmeof, "OEMSecurityProtocolType",
      ),
      secure_hash_allow_list: model_strings(nvmeof, "SecureHashAllowList"),
      security_protocol_type: model_string(nvmeof, "SecurityProtocolType"),
    },
    ssh: {
      comment: model_string(ssh, "Comment"),
      fingerprint: model_string(ssh, "Fingerprint"),
      remote_server_host_name: model_string(ssh, "RemoteServerHostName"),
    },
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
  }
}

///|
/// Fetches exactly the supplied resource URI, then decodes its Key properties.
/// Uses the client's existing GET path, time and response limits.
pub async fn Client::get_key(self : Client, path : String) -> Key {
  self.get(path).key()
}
