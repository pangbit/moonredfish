///|
fn parse_port_fixture(suffix : String) -> @moonredfish.Resource raise {
  let uri = "/redfish/v1/Chassis/Synthetic/NetworkAdapters/1/Ports/1"
  let prefix = "{\"Id\":\"port-1\""
  @moonredfish.parse_resource(
    uri,
    @json.parse(prefix + suffix + "}", preserve_number_repr=true),
  )
}

///|
test "port inventory keeps reported link status and presence distinct" {
  let cases = [
    (",\"LinkStatus\":\"LinkUp\"", "LinkUp"),
    (",\"LinkStatus\":\"LinkDown\"", "LinkDown"),
    (",\"LinkStatus\":\"NoLink\"", "NoLink"),
    ("", "missing"),
    (",\"LinkStatus\":null", "null"),
    (",\"LinkStatus\":\"\"", ""),
    (",\"LinkStatus\":\"FutureLinkState\"", "FutureLinkState"),
    (",\"LinkStatus\":0", "invalid"),
  ]
  for (suffix, expected) in cases {
    let resource = parse_port_fixture(suffix)
    let actual = try resource.port() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      port => {
        assert_eq(port.resource.id, Some("port-1"))
        match port.link_status {
          Missing => "missing"
          Null => "null"
          Value(value) => value
        }
      }
    }
    assert_eq(actual, expected)
  }
}

///|
test "port inventory reads fractional Gbps and retains speed presence" {
  let cases = [
    (
      ",\"LinkStatus\":\"FutureLinkState\",\"CurrentSpeedGbps\":2.5",
      "2.5",
      Some("FutureLinkState"),
    ),
    (",\"CurrentSpeedGbps\":25", "25", None),
    ("", "missing", None),
    (",\"CurrentSpeedGbps\":null", "null", None),
    (
      ",\"LinkStatus\":\"LinkDown\",\"CurrentSpeedGbps\":0",
      "0",
      Some("LinkDown"),
    ),
    (",\"CurrentSpeedGbps\":\"2.5\"", "invalid", None),
  ]
  for (suffix, expected, link) in cases {
    let resource = parse_port_fixture(suffix)
    try resource.port() catch {
      @moonredfish.InvalidResponse(_) => assert_eq(expected, "invalid")
      error => raise error
    } noraise {
      port => {
        match link {
          Some(state) => assert_eq(port.link_status.value(), Some(state))
          None => assert_true(port.link_status is Missing)
        }
        let speed : @moonredfish.Field[Double] = port.current_speed_gbps
        match speed {
          Missing => assert_eq(expected, "missing")
          Null => assert_eq(expected, "null")
          Value(gbps) => {
            guard @json.parse(expected) is Number(expected_gbps, ..) else {
              fail("expected numeric current speed")
            }
            assert_eq(gbps, expected_gbps)
          }
        }
      }
    }
  }
}

///|
test "port EthernetInterface links select interfaces by URI in advertised order" {
  let base = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/"
  let first = base + "1"
  let second = base + "2"
  let inventory : Map[String, Json] = Map([
    (first, { "Id": "eth-a", "SpeedMbps": 1000, "MTUSize": 1500 }),
    (second, { "Id": "eth-b", "SpeedMbps": 10000, "MTUSize": 9000 }),
    (base + "3", { "Id": "eth-unlinked", "SpeedMbps": 2500, "MTUSize": 1500 }),
  ])
  let port = parse_port_fixture(
    ",\"CurrentSpeedGbps\":2.5,\"Links\":{\"EthernetInterfaces\":[{\"@odata.id\":\"\{second}\"},{\"@odata.id\":\"\{first}\"}]}",
  ).port()
  guard port.ethernet_interface_links() is Value(paths) else {
    fail("expected explicit EthernetInterface links")
  }
  assert_eq(paths, [second, first])
  let interfaces = paths.map(uri => {
    guard inventory.get(uri) is Some(body) else { fail("unknown fixture URI") }
    @moonredfish.parse_resource(uri, body).ethernet_interface()
  })
  assert_eq(interfaces.map(item => item.resource.id), [
    Some("eth-b"),
    Some("eth-a"),
  ])
  assert_eq(interfaces.map(item => item.speed_mbps.value()), [
    Some(10000.0),
    Some(1000.0),
  ])
  assert_eq(interfaces.map(item => item.mtu_size_bytes.value()), [
    Some(9000L),
    Some(1500L),
  ])
  assert_eq(port.current_speed_gbps.value(), Some(2.5))
}

///|
test "port EthernetInterface links retain presence and validate each link" {
  for suffix in ["", ",\"Links\":{}"] {
    assert_true(
      parse_port_fixture(suffix).port().ethernet_interface_links() is Missing,
    )
  }
  for suffix in [",\"Links\":null", ",\"Links\":{\"EthernetInterfaces\":null}"] {
    assert_true(
      parse_port_fixture(suffix).port().ethernet_interface_links() is Null,
    )
  }
  let port = parse_port_fixture(",\"Links\":{\"EthernetInterfaces\":[]}").port()
  assert_true(port.ethernet_interface_links() is Value([]))

  let invalid_path_port = parse_port_fixture(
    ",\"Links\":{\"EthernetInterfaces\":[{\"@odata.id\":\"/outside\"}]}",
  ).port()
  try invalid_path_port.ethernet_interface_links() catch {
    @moonredfish.InvalidPath => ()
    error => raise error
  } noraise {
    _ => fail("expected the existing Redfish path check to reject the link")
  }
  let malformed = parse_port_fixture(",\"Links\":{\"EthernetInterfaces\":[{}]}").port()
  try malformed.ethernet_interface_links() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a link without an @odata.id to be rejected")
  }
}
