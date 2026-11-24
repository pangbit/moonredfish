///|
test "Port Ethernet comparison emits scalars and preserves exact MTU bytes" {
  let uri = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/2"
  let body = @json.parse(
    "{\"Id\":\"eth-b\",\"SpeedMbps\":10000,\"MTUSize\":9223372036854775807}",
    preserve_number_repr=true,
  )
  let item = @moonredfish.parse_resource(uri, body).ethernet_interface()
  guard port_ethernet_interface_json(item)
    is {
      "uri": String(projected_uri),
      "id": String("eth-b"),
      "speed_mbps": Number(speed, ..),
      "mtu_bytes": mtu,
      ..
    } else {
    fail("expected scalar Port Ethernet interface fields")
  }
  assert_eq(projected_uri, uri)
  assert_eq(speed, 10000.0)
  assert_eq(mtu.stringify(), "9223372036854775807")
}

///|
test "Port Ethernet comparison emits JSON null for unavailable fields" {
  let uri = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/1"
  let bodies : Array[Json] = [
    {},
    { "Id": null, "SpeedMbps": null, "MTUSize": null },
  ]
  for body in bodies {
    let item = @moonredfish.parse_resource(uri, body).ethernet_interface()
    assert_true(
      port_ethernet_interface_json(item)
      is { "id": Null, "speed_mbps": Null, "mtu_bytes": Null, .. },
    )
  }
}
