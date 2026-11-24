///|
test "key parsing preserves reported SSH and NVMe-oF data without interpreting it" {
  let raw : Json = {
    "KeyString": "synthetic-key: not parsed\n",
    "KeyType": "FutureFormat",
    "UserDescription": "reported description",
    "NVMeoF": {
      "HostKeyId": "different-resource-id",
      "NQN": "future-format",
      "OEMSecurityProtocolType": "vendor-protocol",
      "SecureHashAllowList": ["FutureHash", "SHA256", "FutureHash"],
      "SecurityProtocolType": "FutureProtocol",
    },
    "SSH": {
      "Comment": "synthetic comment",
      "Fingerprint": "not-verified",
      "RemoteServerHostName": "synthetic.example.invalid",
    },
    "Oem": { "Synthetic": 7 },
  }
  let key = @moonredfish.parse_resource("/redfish/v1/Keys/demo", raw).key()
  assert_eq(key.resource.json, raw)
  assert_eq(key.key_string.value(), Some("synthetic-key: not parsed\n"))
  assert_eq(key.key_type.value(), Some("FutureFormat"))
  assert_eq(key.nvmeof.host_key_id.value(), Some("different-resource-id"))
  assert_eq(key.nvmeof.nqn.value(), Some("future-format"))
  assert_eq(
    key.nvmeof.secure_hash_allow_list.value(),
    Some(["FutureHash", "SHA256", "FutureHash"]),
  )
  assert_eq(key.ssh.fingerprint.value(), Some("not-verified"))
}

///|
test "key defaults and string slices follow Go while retaining raw nulls" {
  let empty = @moonredfish.parse_resource("/redfish/v1/Keys/demo", {}).key()
  assert_eq(empty.key_string.value(), Some(""))
  assert_eq(empty.nvmeof.host_key_id.value(), Some(""))
  assert_eq(empty.ssh.comment.value(), Some(""))
  assert_true(empty.nvmeof.secure_hash_allow_list is Null)
  let raw : Json = { "KeyType": null, "NVMeoF": null, "SSH": null }
  let key = @moonredfish.parse_resource("/redfish/v1/Keys/demo", raw).key()
  assert_eq(key.resource.json, raw)
  assert_eq(key.key_type.value(), Some(""))
  assert_eq(key.nvmeof.nqn.value(), Some(""))
  assert_eq(key.ssh.remote_server_host_name.value(), Some(""))
  let list = @moonredfish.parse_resource("/redfish/v1/Keys/demo", {
    "NVMeoF": { "SecureHashAllowList": [null, "FutureHash", null] },
  }).key()
  assert_eq(
    list.nvmeof.secure_hash_allow_list.value(),
    Some(["", "FutureHash", ""]),
  )
  let list = @moonredfish.parse_resource("/redfish/v1/Keys/demo", {
    "NVMeoF": { "SecureHashAllowList": [] },
  }).key()
  assert_eq(list.nvmeof.secure_hash_allow_list.value(), Some([]))
}

///|
test "key decoding validates both nested models independently of KeyType" {
  for
    raw in (
      [
        { "KeyString": 7 },
        { "KeyType": "SSH", "NVMeoF": true },
        { "KeyType": "NVMeoF", "SSH": { "Comment": [] } },
        { "NVMeoF": { "SecureHashAllowList": [false] } },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(@moonredfish.parse_resource("/redfish/v1/Keys/demo", raw).key())
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}
