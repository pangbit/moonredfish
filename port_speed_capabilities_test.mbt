///|
test "each port reports its own speed capability rows and its own current speed" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/"
  let body : Json = {
    "CurrentLinkSpeedMbps": 0,
    "SupportedLinkCapabilities": [
      {
        "LinkNetworkTechnology": "Ethernet",
        "CapableLinkSpeedMbps": [1000, null, 10000],
      },
      { "LinkNetworkTechnology": "FibreChannel", "LinkSpeedMbps": 8000 },
    ],
    "CurrentSpeedGbps": 2.5,
    "LinkConfiguration": [
      {
        "LinkNetworkTechnology": "Ethernet",
        "CapableLinkSpeedGbps": [1, 2.5, 10],
      },
      { "CapableLinkSpeedGbps": [] },
    ],
  }
  let legacy = @moonredfish.parse_resource(uri + "Legacy/P1", body).network_port()
  let modern = @moonredfish.parse_resource(uri + "Ports/P1", body).port()
  guard legacy.supported_link_capabilities() is Value([Value(a), Value(b)]) else {
    fail("expected two legacy rows")
  }
  assert_true(
    a.link_network_technology is Value("Ethernet") &&
    a.capable_link_speed_mbps is Value([Value(1000L), Null, Value(10000L)]),
  )
  assert_true(
    b.link_network_technology is Value("FibreChannel") &&
    b.capable_link_speed_mbps is Missing,
  )
  guard modern.link_configuration() is Value([Value(x), Value(y)]) else {
    fail("expected two modern rows")
  }
  assert_true(
    x.link_network_technology is Value("Ethernet") &&
    x.capable_link_speed_gbps is Value([Value(1.0), Value(2.5), Value(10.0)]),
  )
  assert_true(
    y.link_network_technology is Missing &&
    y.capable_link_speed_gbps is Value([]),
  )
  assert_true(
    legacy.current_link_speed_mbps is Value(0L) &&
    modern.current_speed_gbps is Value(2.5),
  )
}

///|
test "port speed capability arrays retain missing, null, empty and nullable entries" {
  let path = "/redfish/v1/Chassis/demo/NetworkAdapters/A/port"
  let other = @moonredfish.parse_resource(path, {
    "CurrentSpeedGbps": 10,
    "CurrentLinkSpeedMbps": 1000,
  })
  assert_true(other.port().link_configuration() is Missing)
  assert_true(other.network_port().supported_link_capabilities() is Missing)
  let cleared = @moonredfish.parse_resource(path, {
    "LinkConfiguration": null,
    "SupportedLinkCapabilities": null,
  })
  assert_true(
    cleared.port().link_configuration() is Null &&
    cleared.network_port().supported_link_capabilities() is Null,
  )
  let empty = @moonredfish.parse_resource(path, {
    "LinkConfiguration": [],
    "SupportedLinkCapabilities": [],
  })
  assert_true(
    empty.port().link_configuration() is Value([]) &&
    empty.network_port().supported_link_capabilities() is Value([]),
  )
  let saved = @moonredfish.parse_resource(path, {
    "SupportedLinkCapabilities": [null, { "CapableLinkSpeedMbps": [] }],
    "LinkConfiguration": [{ "CapableLinkSpeedGbps": null }, null],
  })
  assert_true(
    saved.network_port().supported_link_capabilities()
    is Value([Null, Value({ capable_link_speed_mbps: Value([]), .. })]),
  )
  assert_true(
    saved.port().link_configuration()
    is Value([Value({ capable_link_speed_gbps: Null, .. }), Null]),
  )
  assert_true(
    saved.network_port().current_link_speed_mbps is Missing &&
    saved.port().current_speed_gbps is Missing,
  )
}
