///|
test "current interface addresses preserve family, order and field presence" {
  let iface = @moonredfish.parse_resource(
    "/redfish/v1/Systems/demo/EthernetInterfaces/2",
    {
      "IPv4Addresses": [
        { "Address": "192.0.2.9", "AddressOrigin": "DHCP" },
        { "Address": "192.0.2.4", "AddressOrigin": "Static" },
        { "Address": null },
        {},
      ],
      "IPv4StaticAddresses": [{ "Address": "198.51.100.1" }],
      "IPv6Addresses": [{ "Address": "2001:db8::2", "AddressOrigin": "SLAAC" }],
    },
  ).ethernet_interface()
  guard iface.ipv4_addresses() is Value([first, second, blank, absent]) else {
    fail("expected four reported IPv4 entries")
  }
  assert_eq(first.address.value(), Some("192.0.2.9"))
  assert_eq(first.address_origin.value(), Some("DHCP"))
  assert_eq(second.address.value(), Some("192.0.2.4"))
  assert_eq(second.address_origin.value(), Some("Static"))
  assert_true(blank.address is Null)
  assert_true(absent.address is Missing && absent.address_origin is Missing)
  guard iface.ipv6_addresses() is Value([item]) else { fail("expected IPv6") }
  assert_eq(item.address.value(), Some("2001:db8::2"))
  assert_eq(item.address_origin.value(), Some("SLAAC"))
}

///|
test "missing null and empty current address lists stay distinct" {
  let uri = "/redfish/v1/Systems/demo/EthernetInterfaces/1"
  let iface = @moonredfish.parse_resource(uri, {
    "IPv4StaticAddresses": [{ "Address": "198.51.100.1" }],
    "IPv6Addresses": [],
  }).ethernet_interface()
  assert_true(
    iface.ipv4_addresses() is Missing && iface.ipv6_addresses() is Value([]),
  )
  let other = @moonredfish.parse_resource(uri, {
    "IPv4Addresses": [],
    "IPv6Addresses": null,
  }).ethernet_interface()
  assert_true(
    other.ipv4_addresses() is Value([]) && other.ipv6_addresses() is Null,
  )
}

///|
test "an invalid address entry leaves link state and the other family readable" {
  let uri = "/redfish/v1/Systems/demo/EthernetInterfaces/1"
  let iface = @moonredfish.parse_resource(uri, {
    "LinkStatus": "LinkUp",
    "IPv4Addresses": [{ "Address": 12 }],
    "IPv6Addresses": [{ "Address": "2001:db8::3" }],
  }).ethernet_interface()
  try iface.ipv4_addresses() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a typed address error")
  }
  assert_eq(iface.link_status.value(), Some("LinkUp"))
  guard iface.ipv6_addresses() is Value([addr]) else { fail("expected IPv6") }
  assert_eq(addr.address.value(), Some("2001:db8::3"))
}

///|
async test "interface addresses and failures stay with the physical port that declared them" {
  let rack = "/redfish/v1/Chassis/demo"
  let adapters = rack + "/NetworkAdapters"
  let ports = adapters + "/nic/Ports"
  let interfaces = "/redfish/v1/Systems/demo/EthernetInterfaces"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let client = @moonredfish.Client::from_inventory(
    Map([
      (rack, { "NetworkAdapters": link(adapters) }),
      (adapters, { "Members": [link(adapters + "/nic")] }),
      (adapters + "/nic", { "Ports": link(ports) }),
      (ports, { "Members": [link(ports + "/a"), link(ports + "/b")] }),
      (
        ports + "/a",
        {
          "LinkStatus": "LinkUp",
          "Links": {
            "EthernetInterfaces": [
              link(interfaces + "/2"),
              link(interfaces + "/unavailable"),
              link(interfaces + "/1"),
            ],
          },
        },
      ),
      (
        ports + "/b",
        {
          "LinkStatus": "LinkDown",
          "Links": { "EthernetInterfaces": [link(interfaces + "/3")] },
        },
      ),
      (interfaces + "/2", { "IPv4Addresses": [{ "Address": "192.0.2.2" }] }),
      (interfaces + "/1", { "IPv4Addresses": [{ "Address": "192.0.2.1" }] }),
      (interfaces + "/3", { "IPv4Addresses": [] }),
    ]),
  )
  let chassis = client.get(rack).chassis_info()
  guard chassis.network_adapters(client).items is Value([adapter]) else {
    fail("expected a network adapter")
  }
  guard adapter.ports(client).items is Value([a, b]) else {
    fail("expected both advertised ports")
  }
  assert_eq(a.resource.uri, ports + "/a")
  assert_eq(a.link_status.value(), Some("LinkUp"))
  guard a.ethernet_interface_links() is Value(paths) else {
    fail("expected interfaces")
  }
  let result = client.get_objects(paths, resource => {
    let iface = resource.ethernet_interface()
    (iface.resource.uri, iface.ipv4_addresses())
  })
  assert_eq(result.failures.length(), 1)
  assert_true(
    result.failures.get(interfaces + "/unavailable")
    is Some(@moonredfish.HttpStatus(404)),
  )
  guard result.items
    is Value([(first, Value([first_ip])), (last, Value([last_ip]))]) else {
    fail("expected both readable interfaces")
  }
  assert_eq(
    (first, first_ip.address.value()),
    (interfaces + "/2", Some("192.0.2.2")),
  )
  assert_eq(
    (last, last_ip.address.value()),
    (interfaces + "/1", Some("192.0.2.1")),
  )
  assert_eq(b.resource.uri, ports + "/b")
  assert_eq(b.link_status.value(), Some("LinkDown"))
  guard b.ethernet_interface_links() is Value(other_paths) else {
    fail("expected the second port's interface")
  }
  let other = client.get_objects(
    other_paths,
    @moonredfish.Resource::ethernet_interface,
  )
  assert_true(other.failures.is_empty())
  guard other.items is Value([iface]) else {
    fail("expected the readable interface")
  }
  assert_eq(iface.resource.uri, interfaces + "/3")
  assert_true(iface.ipv4_addresses() is Value([]))
}
