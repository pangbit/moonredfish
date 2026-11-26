///|
async test "legacy network ports page independently and retain a missing member" {
  let uri = "/redfish/v1/Chassis/shelf/NetworkAdapters/A"
  let legacy = uri + "/LegacySockets"
  let modern = uri + "/Ports"
  let next = legacy + "?cursor=next"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        legacy,
        {
          "Members": [link(legacy + "/9"), link(legacy + "/missing")],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(legacy + "/1")] }),
      (
        legacy + "/9",
        {
          "Id": "9",
          "PhysicalPortNumber": "09",
          "LinkStatus": "Down",
          "CurrentLinkSpeedMbps": 0,
          "Status": {
            "State": "Enabled",
            "Health": "OK",
            "HealthRollup": "Warning",
          },
          "AssociatedNetworkAddresses": [
            "02:00:00:00:aB:09", "02:00:00:00:0c:01", "02:00:00:00:aB:09",
          ],
        },
      ),
      (
        legacy + "/1",
        {
          "Id": "1",
          "PhysicalPortNumber": "01",
          "LinkStatus": "Up",
          "CurrentLinkSpeedMbps": 1000,
        },
      ),
      (modern, { "Members": [link(modern + "/1")] }),
      (
        modern + "/1",
        { "Id": "1", "LinkStatus": "LinkUp", "CurrentSpeedGbps": 2.5 },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let nic = parse_resource(uri, {
    "NetworkPorts": link(legacy),
    "Ports": link(modern),
  }).network_adapter()
  let result = nic.network_ports(client)
  guard result.items is Value([a, b]) else {
    fail("expected the two captured legacy ports")
  }
  assert_eq([a.resource.uri, b.resource.uri], [legacy + "/9", legacy + "/1"])
  assert_eq([a.physical_port_number.value(), b.physical_port_number.value()], [
    Some("09"),
    Some("01"),
  ])
  assert_eq([a.link_status.value(), b.link_status.value()], [
    Some("Down"),
    Some("Up"),
  ])
  assert_eq(
    [a.current_link_speed_mbps.value(), b.current_link_speed_mbps.value()],
    [Some(0L), Some(1000L)],
  )
  guard a.status is Value(status) else {
    fail("expected the first port's reported status")
  }
  assert_true(
    status.state is Value("Enabled") &&
    status.health is Value("OK") &&
    status.health_rollup is Value("Warning"),
  )
  assert_true(
    a.associated_network_addresses
    is Value(
      [
        Value("02:00:00:00:aB:09"),
        Value("02:00:00:00:0c:01"),
        Value("02:00:00:00:aB:09"),
      ]
    ),
  )
  assert_true(b.status is Missing && b.associated_network_addresses is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(legacy + "/missing") is Some(HttpStatus(404)))
  let observed = reads.copy()
  observed.sort_by(String::lexical_compare)
  let expected = [
    legacy,
    next,
    legacy + "/9",
    legacy + "/1",
    legacy + "/missing",
  ]
  expected.sort_by(String::lexical_compare)
  assert_eq(observed, expected)
  reads.clear()
  let current = nic.ports(client)
  guard current.items is Value([port]) && current.failures.is_empty() else {
    fail("expected the modern port")
  }
  assert_eq(port.resource.uri, modern + "/1")
  assert_true(
    port.current_speed_gbps is Value(2.5) && port.link_status is Value("LinkUp"),
  )
  assert_eq(reads, [modern, modern + "/1"])
}

///|
async test "an absent network port collection never falls back to the other link" {
  let uri = "/redfish/v1/Chassis/shelf/NetworkAdapters/A"
  let link : Json = { "@odata.id": Json::string(uri + "/some-ports") }
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  let modern_only = parse_resource(uri, { "Ports": link }).network_adapter()
  let legacy_only = parse_resource(uri, { "NetworkPorts": link }).network_adapter()
  let explicit = parse_resource(uri, { "NetworkPorts": null, "Ports": link }).network_adapter()
  for adapter in [modern_only, explicit] {
    let result = adapter.network_ports(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  let result = legacy_only.ports(client)
  assert_true(result.items is Null && result.failures.is_empty())
  assert_eq(reads, [])
  let saved = parse_resource(uri + "/record", { "PhysicalPortNumber": null }).network_port()
  assert_true(
    saved.physical_port_number is Null &&
    saved.current_link_speed_mbps is Missing &&
    saved.link_status is Missing,
  )
}

///|
test "legacy port keeps configured technology and negotiated flow control independent" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/NetworkPorts/1"
  let port = parse_resource(uri, {
    "ActiveLinkTechnology": "FutureLink",
    "SupportedLinkCapabilities": [{ "LinkNetworkTechnology": "Ethernet" }],
    "FlowControlConfiguration": "FutureSetting",
    "FlowControlStatus": "FutureResult",
  }).network_port()
  assert_true(port.active_link_technology() is Value("FutureLink"))
  assert_true(port.flow_control_configuration() is Value("FutureSetting"))
  assert_true(port.flow_control_status() is Value("FutureResult"))
}

///|
test "legacy port preserves absent, null and explicitly disabled flow reports" {
  let uri = "/redfish/v1/Chassis/rack/NetworkAdapters/A/NetworkPorts/1"
  let omitted = parse_resource(uri, {
    "LinkStatus": "Up",
    "CurrentLinkSpeedMbps": 1000,
    "SupportedLinkCapabilities": [{ "LinkNetworkTechnology": "Ethernet" }],
    "AssociatedNetworkAddresses": ["02:00:00:00:00:01"],
  }).network_port()
  assert_true(omitted.active_link_technology() is Missing)
  assert_true(omitted.flow_control_configuration() is Missing)
  assert_true(omitted.flow_control_status() is Missing)
  let cleared = parse_resource(uri, {
    "ActiveLinkTechnology": null,
    "FlowControlConfiguration": null,
    "FlowControlStatus": null,
  }).network_port()
  assert_true(cleared.active_link_technology() is Null)
  assert_true(cleared.flow_control_configuration() is Null)
  assert_true(cleared.flow_control_status() is Null)
  let configured = parse_resource(uri, { "FlowControlConfiguration": "None" }).network_port()
  assert_true(configured.flow_control_configuration() is Value("None"))
  assert_true(configured.flow_control_status() is Missing)
}

///|
test "legacy port status and address lists retain explicit null and empty values" {
  let uri = "/redfish/v1/Chassis/shelf/NetworkAdapters/A/LegacySockets/1"
  let cleared = parse_resource(uri, {
    "Status": null,
    "AssociatedNetworkAddresses": null,
  }).network_port()
  assert_true(
    cleared.status is Null && cleared.associated_network_addresses is Null,
  )
  let partial = parse_resource(uri, {
    "Status": { "Health": null },
    "AssociatedNetworkAddresses": [],
  }).network_port()
  guard partial.status is Value(status) else {
    fail("expected a reported status object")
  }
  assert_true(
    status.state is Missing &&
    status.health is Null &&
    status.health_rollup is Missing,
  )
  assert_true(partial.associated_network_addresses is Value([]))
  let mixed = parse_resource(uri, {
    "AssociatedNetworkAddresses": [null, "", "  saved text  "],
  }).network_port()
  assert_true(
    mixed.associated_network_addresses
    is Value([Null, Value(""), Value("  saved text  ")]),
  )
}
