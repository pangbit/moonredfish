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

///|
test "saved port auto speed negotiation keeps the original row positions" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"
  let port = @moonredfish.parse_resource(uri, {
    "LinkConfiguration": [
      { "LinkNetworkTechnology": "Ethernet", "AutoSpeedNegotiationCapable": true, "AutoSpeedNegotiationEnabled": false },
      null,
      { "LinkNetworkTechnology": "Ethernet", "AutoSpeedNegotiationCapable": null, "AutoSpeedNegotiationEnabled": true },
      { "LinkNetworkTechnology": "FutureTechnology", "AutoSpeedNegotiationCapable": false },
      { "AutoSpeedNegotiationEnabled": null },
    ],
  }).port()
  guard port.auto_speed_negotiation() is Value([Value(a), Null, Value(b), Value(c), Value(d)]) else {
    fail("expected five rows in archive order")
  }
  assert_true(a.link_network_technology is Value("Ethernet") && b.link_network_technology is Value("Ethernet"))
  assert_true(a.auto_speed_negotiation_capable is Value(true) && a.auto_speed_negotiation_enabled is Value(false))
  assert_true(b.auto_speed_negotiation_capable is Null && b.auto_speed_negotiation_enabled is Value(true))
  assert_true(c.link_network_technology is Value("FutureTechnology"))
  assert_true(c.auto_speed_negotiation_capable is Value(false) && c.auto_speed_negotiation_enabled is Missing)
  assert_true(d.auto_speed_negotiation_capable is Missing && d.auto_speed_negotiation_enabled is Null)
}

///|
test "saved port auto speed negotiation requires a report on that row" {
  let read = fn(body : Json) raise {
    let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/2"
    @moonredfish.parse_resource(uri, body).port().auto_speed_negotiation()
  }
  assert_true(read({ "SupportedLinkCapabilities": [{ "AutoSpeedNegotiation": true }] }) is Missing)
  assert_true(read({ "LinkConfiguration": null }) is Null)
  assert_true(read({ "LinkConfiguration": [] }) is Value([]))
  guard read({
    "CurrentSpeedGbps": 10, "AutoSpeedNegotiationEnabled": true,
    "LinkConfiguration": [{ "CapableLinkSpeedGbps": [1, 10] }],
  }) is Value([Value(row)]) else { fail("expected the saved speed row") }
  assert_true(row.auto_speed_negotiation_capable is Missing && row.auto_speed_negotiation_enabled is Missing)
}

///|
test "configured network links preserve both array positions and paired values" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"
  let port = @moonredfish.parse_resource(uri, {
    "LinkConfiguration": [
      { "LinkNetworkTechnology": "Ethernet", "ConfiguredNetworkLinks": [
          { "ConfiguredLinkSpeedGbps": 2.5, "ConfiguredWidth": 4 },
          null, { "ConfiguredLinkSpeedGbps": null, "ConfiguredWidth": 0 },
          { "ConfiguredLinkSpeedGbps": 0 },
      ] },
      null, { "LinkNetworkTechnology": "Ethernet", "ConfiguredNetworkLinks": [] },
      { "ConfiguredNetworkLinks": null }, {},
    ],
  }).port()
  guard port.configured_network_links() is Value([Value(a), Null, Value(b), Value(c), Value(d)]) else {
    fail("expected five configuration rows")
  }
  assert_true(a.link_network_technology is Value("Ethernet") && b.link_network_technology is Value("Ethernet"))
  guard a.configured_network_links is Value([Value(x), Null, Value(y), Value(z)]) else {
    fail("expected four configured pairs")
  }
  assert_true(x.speed_gbps_per_lane is Value(2.5) && x.configured_width is Value(4L))
  assert_true(y.speed_gbps_per_lane is Null && y.configured_width is Value(0L))
  assert_true(z.speed_gbps_per_lane is Value(0.0) && z.configured_width is Missing)
  assert_true(b.configured_network_links is Value([]) && c.configured_network_links is Null)
  assert_true(d.configured_network_links is Missing)
}

///|
test "configured network links require a declaration on the selected row" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/2"
  let read = fn(body : Json) raise { @moonredfish.parse_resource(uri, body).port().configured_network_links() }
  assert_true(read({ "ConfiguredNetworkLinks": [], "CurrentSpeedGbps": 10 }) is Missing)
  assert_true(read({ "LinkConfiguration": null }) is Null)
  assert_true(read({ "LinkConfiguration": [] }) is Value([]))
  guard read({ "ConfiguredWidth": 8, "CurrentSpeedGbps": 40, "LinkConfiguration": [
    { "CapableLinkSpeedGbps": [10], "AutoSpeedNegotiationEnabled": true },
    { "ConfiguredNetworkLinks": [{ "ConfiguredWidth": null }] },
  ] }) is Value([Value(first), Value(second)]) else { fail("expected two rows") }
  assert_true(first.configured_network_links is Missing)
  guard second.configured_network_links is Value([Value(pair)]) else { fail("expected saved pair") }
  assert_true(pair.speed_gbps_per_lane is Missing && pair.configured_width is Null)
}

///|
test "port width reads only the physical link count from the saved port" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"
  let read = fn(body : Json) raise { @moonredfish.parse_resource(uri, body).port().width() }
  let body = @json.parse(
    (
      #|{"Width":9007199254740993,"CurrentSpeedGbps":25,
      #| "LinkConfiguration":[{"ConfiguredNetworkLinks":[{"ConfiguredWidth":4}]}]}
    ),
    preserve_number_repr=true,
  )
  assert_true(read(body) is Value(9007199254740993L))
  assert_true(read({ "Width": 0 }) is Value(0L))
  assert_true(read({ "Width": null, "ConfiguredWidth": 4 }) is Null)
  assert_true(read({
    "CurrentSpeedGbps": 25,
    "LinkConfiguration": [{ "ConfiguredNetworkLinks": [{ "ConfiguredWidth": 4 }] }],
  }) is Missing)
}
