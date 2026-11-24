///|
test "ethernet inventory exposes the reported MTU and retains its presence" {
  let uri = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/1"
  let prefix = "{\"InterfaceEnabled\":true,\"LinkStatus\":\"LinkUp\""
  let cases = [
    (",\"MTUSize\":1500", "1500"),
    (",\"MTUSize\":9000", "9000"),
    ("", "missing"),
    (",\"MTUSize\":null", "null"),
    (",\"MTUSize\":0", "0"),
    (",\"MTUSize\":-9223372036854775808", "-9223372036854775808"),
    (",\"MTUSize\":9223372036854775807", "9223372036854775807"),
    (",\"MTUSize\":-9223372036854775809", "invalid"),
    (",\"MTUSize\":9223372036854775808", "invalid"),
    (",\"MTUSize\":1500.0", "invalid"),
  ]
  for (suffix, expected) in cases {
    let resource = @moonredfish.parse_resource(
      uri,
      @json.parse(prefix + suffix + "}", preserve_number_repr=true),
    )
    let actual = try resource.ethernet_interface() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      ethernet => {
        assert_eq(ethernet.interface_enabled.value(), Some(true))
        assert_eq(ethernet.link_status.value(), Some("LinkUp"))
        let mtu : @moonredfish.Field[Int64] = ethernet.mtu_size_bytes
        match mtu {
          Missing => "missing"
          Null => "null"
          Value(bytes) => bytes.to_string()
        }
      }
    }
    assert_eq(actual, expected)
  }
}
