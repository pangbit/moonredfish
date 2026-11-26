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

///|
test "each port reads its own frame size and signal report" {
  let base = "/redfish/v1/Chassis/rack/NetworkAdapters/A"
  let legacy = @moonredfish.parse_resource(base + "/NetworkPorts/1", {
    "MaxFrameSize": 9216,
    "PortMaximumMTU": 9000,
    "LinkStatus": "Down",
    "SignalDetected": true,
  }).network_port()
  let modern = @moonredfish.parse_resource(base + "/Ports/1", {
    "MaxFrameSize": 1518,
    "LinkStatus": "NoLink",
    "SignalDetected": false,
  }).port()
  let interface_ = @moonredfish.parse_resource(
    "/redfish/v1/Systems/demo/EthernetInterfaces/1",
    { "MTUSize": 1500 },
  ).ethernet_interface()
  assert_true(legacy.port_maximum_mtu_bytes() is Value(9000L))
  assert_true(legacy.max_frame_size_bytes() is Value(9216L))
  assert_true(legacy.signal_detected() is Value(true))
  assert_true(modern.max_frame_size_bytes() is Value(1518L))
  assert_true(modern.signal_detected() is Value(false))
  assert_true(interface_.mtu_size_bytes is Value(1500L))
}

///|
test "port limits retain omissions, nulls and numeric reports independently" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A"
  let old_port = uri + "/NetworkPorts/1"
  let port = uri + "/Ports/1"
  let legacy = @moonredfish.parse_resource(old_port, { "MaxFrameSize": 9216 }).network_port()
  assert_true(legacy.port_maximum_mtu_bytes() is Missing)
  let cleared = @moonredfish.parse_resource(old_port, {
    "PortMaximumMTU": null,
    "MaxFrameSize": 9216,
  }).network_port()
  assert_true(cleared.port_maximum_mtu_bytes() is Null)
  let measured = @moonredfish.parse_resource(port, {
    "CurrentSpeedGbps": 2.5,
    "LinkConfiguration": [{ "CapableLinkSpeedGbps": [1, 10] }],
  }).port()
  assert_true(measured.max_speed_gbps() is Missing)
  let unknown = @moonredfish.parse_resource(port, {
    "MaxSpeedGbps": null,
    "CurrentSpeedGbps": 2.5,
  }).port()
  assert_true(unknown.max_speed_gbps() is Null)
  let reported = @moonredfish.parse_resource(port, {
    "MaxSpeedGbps": 12.5,
    "CurrentSpeedGbps": 2.5,
  }).port()
  assert_true(reported.max_speed_gbps() is Value(12.5))
  assert_true(reported.current_speed_gbps is Value(2.5))
}

///|
test "absent or null port reports stay unknown even with link or MTU data" {
  let base = "/redfish/v1/Chassis/rack/NetworkAdapters/A"
  let missing : Json = { "PortMaximumMTU": 9000, "LinkStatus": "Up" }
  let legacy = @moonredfish.parse_resource(base + "/NetworkPorts/1", missing).network_port()
  let modern = @moonredfish.parse_resource(base + "/Ports/1", {
    "LinkStatus": "LinkUp",
  }).port()
  assert_true(
    legacy.max_frame_size_bytes() is Missing &&
    legacy.signal_detected() is Missing,
  )
  assert_true(
    modern.max_frame_size_bytes() is Missing &&
    modern.signal_detected() is Missing,
  )
  let cleared : Json = { "MaxFrameSize": null, "SignalDetected": null }
  let legacy_null = @moonredfish.parse_resource(
    base + "/NetworkPorts/1",
    cleared,
  ).network_port()
  let modern_null = @moonredfish.parse_resource(base + "/Ports/1", cleared).port()
  assert_true(
    legacy_null.max_frame_size_bytes() is Null &&
    legacy_null.signal_detected() is Null,
  )
  assert_true(
    modern_null.max_frame_size_bytes() is Null &&
    modern_null.signal_detected() is Null,
  )
}

///|
test "modern port physical identity, medium and protocol are independent strings" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Ports/member-A"
  let port = @moonredfish.parse_resource(uri, {
    "Id": "record-B",
    "PortId": "0007",
    "PortMedium": "FutureMedium",
    "PortProtocol": "FutureProtocol",
    "LinkNetworkTechnology": "InfiniBand",
  }).port()
  assert_eq(port.resource.uri, uri)
  assert_eq(port.resource.id, Some("record-B"))
  assert_true(port.port_id() is Value("0007"))
  assert_true(port.port_medium() is Value("FutureMedium"))
  assert_true(port.port_protocol() is Value("FutureProtocol"))
  assert_true(port.link_network_technology() is Value("InfiniBand"))
}

///|
test "modern port physical properties retain presence without fallback" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Ports/member-A"
  let omitted = @moonredfish.parse_resource(uri, {
    "Id": "record-B",
    "RemotePortId": "remote-id",
    "Location": { "PartLocation": { "ServiceLabel": "label" } },
    "LinkNetworkTechnology": "Ethernet",
  }).port()
  assert_true(omitted.port_id() is Missing)
  assert_true(omitted.port_medium() is Missing)
  assert_true(omitted.port_protocol() is Missing)
  let explicit = @moonredfish.parse_resource(uri, {
    "PortId": null,
    "PortMedium": null,
    "PortProtocol": null,
  }).port()
  assert_true(explicit.port_id() is Null)
  assert_true(explicit.port_medium() is Null)
  assert_true(explicit.port_protocol() is Null)
  let literal = @moonredfish.parse_resource(uri, {
    "PortId": " 00:B-07 ",
    "PortMedium": "",
    "PortProtocol": "",
  }).port()
  assert_true(literal.port_id() is Value(" 00:B-07 "))
  assert_true(literal.port_medium() is Value(""))
  assert_true(literal.port_protocol() is Value(""))
}

///|
test "a modern port keeps desired, observed, current technology and own status separate" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Ports/P1"
  let port = @moonredfish.parse_resource(uri, {
    "LinkState": "DesiredFuture",
    "LinkStatus": "NoLink",
    "LinkNetworkTechnology": "CurrentFuture",
    "LinkConfiguration": [{ "LinkNetworkTechnology": "Ethernet" }],
    "Status": {
      "State": "Updating",
      "Health": "FutureHealth",
      "HealthRollup": "Warning",
    },
  }).port()
  assert_true(
    port.link_state() is Value("DesiredFuture") &&
    port.link_status is Value("NoLink"),
  )
  assert_true(port.link_network_technology() is Value("CurrentFuture"))
  guard port.status() is Value(s) else {
    fail("expected the port's Status object")
  }
  assert_true(
    s.state is Value("Updating") &&
    s.health is Value("FutureHealth") &&
    s.health_rollup is Value("Warning"),
  )
}

///|
test "a modern port retains omitted and null reports independently" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Ports/P1"
  let omitted = @moonredfish.parse_resource(uri, {
    "LinkStatus": "LinkUp",
    "CurrentSpeedGbps": 25,
    "LinkConfiguration": [{ "LinkNetworkTechnology": "Ethernet" }],
    "SFP": { "Status": { "Health": "OK" } },
  }).port()
  assert_true(
    omitted.link_state() is Missing &&
    omitted.link_network_technology() is Missing &&
    omitted.status() is Missing,
  )
  let explicit = @moonredfish.parse_resource(uri, {
    "LinkState": null,
    "LinkStatus": null,
    "LinkNetworkTechnology": null,
    "Status": null,
  }).port()
  assert_true(
    explicit.link_state() is Null &&
    explicit.link_status is Null &&
    explicit.link_network_technology() is Null &&
    explicit.status() is Null,
  )
  let partial = @moonredfish.parse_resource(uri, {
    "LinkState": "",
    "Status": { "State": null, "HealthRollup": "" },
  }).port()
  guard partial.status() is Value(s) else {
    fail("expected partial port status")
  }
  assert_true(
    partial.link_state() is Value("") &&
    s.state is Null &&
    s.health is Missing &&
    s.health_rollup is Value(""),
  )
}

///|
test "saved modern port flow control reads only Ethernet" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"
  let saved = @moonredfish.parse_resource(uri, {
    "FlowControlConfiguration": "None", "FlowControlStatus": "TX",
    "Ethernet": { "FlowControlConfiguration": "TX_RX", "FlowControlStatus": "RX" },
  })
  let port = saved.port()
  assert_true(port.flow_control_configuration() is Value("TX_RX"))
  assert_true(port.flow_control_status() is Value("RX"))
  let legacy = saved.network_port()
  assert_true(legacy.flow_control_configuration() is Value("None"))
  assert_true(legacy.flow_control_status() is Value("TX"))
}

///|
test "saved modern port flow control preserves independent field states" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/2"
  let read = fn(body : Json) raise { @moonredfish.parse_resource(uri, body).port() }
  let absent = read({ "FlowControlConfiguration": "TX_RX", "FlowControlStatus": "TX" })
  assert_true(absent.flow_control_configuration() is Missing && absent.flow_control_status() is Missing)
  let cleared = read({ "Ethernet": null })
  assert_true(cleared.flow_control_configuration() is Null && cleared.flow_control_status() is Null)
  let partial = read({ "Ethernet": { "FlowControlConfiguration": null } })
  assert_true(partial.flow_control_configuration() is Null && partial.flow_control_status() is Missing)
  let result = read({ "Ethernet": { "FlowControlStatus": "FutureNegotiatedMode" } })
  assert_true(result.flow_control_configuration() is Missing && result.flow_control_status() is Value("FutureNegotiatedMode"))
  let configured = read({ "Ethernet": { "FlowControlConfiguration": "", "FlowControlStatus": null } })
  assert_true(configured.flow_control_configuration() is Value("") && configured.flow_control_status() is Null)
}

///|
test "saved port Ethernet settings read the two nested flags independently" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"
  let port = @moonredfish.parse_resource(uri, {
    "EEEEnabled": true, "LLDPEnabled": false,
    "Ethernet": { "EEEEnabled": false, "LLDPEnabled": true },
  }).port()
  assert_true(port.eee_enabled() is Value(false))
  assert_true(port.lldp_enabled() is Value(true))
  let other = @moonredfish.parse_resource(uri, {
    "Ethernet": { "EEEEnabled": true, "LLDPEnabled": false },
  }).port()
  assert_true(other.eee_enabled() is Value(true) && other.lldp_enabled() is Value(false))
}

///|
test "saved port Ethernet settings retain null and missing flags" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/2"
  let read = fn(body : Json) raise { @moonredfish.parse_resource(uri, body).port() }
  let absent = read({ "LLDPEnabled": true, "EEEEnabled": true })
  assert_true(absent.eee_enabled() is Missing && absent.lldp_enabled() is Missing)
  let cleared = read({ "Ethernet": null })
  assert_true(cleared.eee_enabled() is Null && cleared.lldp_enabled() is Null)
  let partial = read({ "Ethernet": { "EEEEnabled": null } })
  assert_true(partial.eee_enabled() is Null && partial.lldp_enabled() is Missing)
  let reverse = read({ "Ethernet": { "LLDPEnabled": null } })
  assert_true(reverse.eee_enabled() is Missing && reverse.lldp_enabled() is Null)
}

///|
test "saved port Fibre Channel connection type preserves the reported text" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/3"
  for reported in ["NotConnected", "ExtenderFabric", "EPort", "", " FutureFC "] {
    let port = @moonredfish.parse_resource(uri, {
      "PortProtocol": "FC", "LinkStatus": "LinkUp", "PortConnectionType": "FPort",
      "FibreChannel": { "PortConnectionType": Json::string(reported) },
    }).port()
    assert_eq(port.fibre_channel_connection_type().value(), Some(reported))
    assert_true(port.link_status is Value("LinkUp") && port.port_protocol() is Value("FC"))
  }
}

///|
test "saved port Fibre Channel connection type retains null and missing" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/3"
  let read = fn(body : Json) raise {
    @moonredfish.parse_resource(uri, body).port().fibre_channel_connection_type()
  }
  assert_true(read({ "PortConnectionType": "NPort", "LinkStatus": "LinkUp" }) is Missing)
  assert_true(read({ "FibreChannel": {}, "Ethernet": { "PortConnectionType": "FPort" } }) is Missing)
  assert_true(read({ "FibreChannel": null }) is Null)
  assert_true(read({ "FibreChannel": { "PortConnectionType": null } }) is Null)
}
