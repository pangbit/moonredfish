///|
async test "adapter network device functions use the advertised collection, not ports or PCIe functions" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
  let functions = adapter + "/Functions"
  let next = functions + "?cursor=second"
  let first = functions + "/0"
  let unavailable = functions + "/unavailable"
  let last = functions + "/1"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let archive = Client::from_inventory(
    Map([
      (
        adapter,
        {
          "NetworkDeviceFunctions": link(functions),
          "Ports": link(adapter + "/Ports"),
          "PCIeFunctions": link(adapter + "/PCIeFunctions"),
        },
      ),
      (
        functions,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "0",
          "NetDevFuncType": "Ethernet",
          "NetDevFuncCapabilities": ["Ethernet", null, "VendorTransport"],
          "DeviceEnabled": false,
          "VirtualFunctionsEnabled": true,
          "MaxVirtualFunctions": 64,
          "Status": { "Health": "OK" },
          "Metrics": link(first + "/Telemetry"),
        },
      ),
      (
        last,
        {
          "Id": "1",
          "NetDevFuncType": "VendorTransport",
          "NetDevFuncCapabilities": [],
          "DeviceEnabled": null,
          "MaxVirtualFunctions": 0,
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..archive,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let nic = client.get(adapter).network_adapter()
  let result = nic.network_device_functions(client)
  guard result.items is Value([a, b]) else {
    fail("expected two declared network functions")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.technology.value(), Some("Ethernet"))
  assert_eq(b.technology.value(), Some("VendorTransport"))
  guard a.capabilities
    is Value([Value("Ethernet"), Null, Value("VendorTransport")]) else {
    fail("expected original capabilities order and null entry")
  }
  assert_true(b.capabilities is Value([]))
  assert_eq(a.device_enabled.value(), Some(false))
  assert_eq(a.virtual_functions_enabled.value(), Some(true))
  assert_eq(a.max_virtual_functions.value(), Some(64L))
  assert_eq(a.status.value().unwrap().health.value(), Some("OK"))
  assert_true(
    b.device_enabled is Null && b.virtual_functions_enabled is Missing,
  )
  assert_eq(b.max_virtual_functions.value(), Some(0L))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [adapter, functions, next, first, unavailable, last])
  assert_eq(client.get_network_device_function(last).resource.uri, last)
}

///|
async test "network functions are not inferred without a declared collection" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let bodies : Array[Json] = [
    {
      "Ports": {
        "@odata.id": "/redfish/v1/Chassis/rack/NetworkAdapters/B/Ports",
      },
    },
    { "NetworkDeviceFunctions": null },
  ]
  for body in bodies {
    let result = parse_resource(adapter, body)
      .network_adapter()
      .network_device_functions(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "saved assignable port counts use independent root annotations" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
  let wire = @json.parse(
    (
      #|{"AssignablePhysicalNetworkPorts":[],"AssignablePhysicalPorts":[],
      #| "AssignablePhysicalNetworkPorts@odata.count":9007199254740993,"AssignablePhysicalPorts@odata.count":0}
    ),
    preserve_number_repr=true,
  )
  let device = parse_resource(uri, wire).network_device_function()
  assert_true(device.assignable_physical_network_ports_count() is Value(9007199254740993L))
  assert_true(device.assignable_physical_ports_count() is Value(0L))
  let legacy = parse_resource(uri, { "AssignablePhysicalPorts@odata.count": 3 }).network_device_function()
  assert_true(legacy.assignable_physical_network_ports_count() is Missing)
  assert_true(legacy.assignable_physical_ports_count() is Value(3L))
}

///|
test "saved assignable port counts distinguish missing, null and zero" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/2"
  let modern = parse_resource(uri, {
    "AssignablePhysicalNetworkPorts@odata.count": 0, "AssignablePhysicalPorts@odata.count": null,
  }).network_device_function()
  assert_true(modern.assignable_physical_network_ports_count() is Value(0L))
  assert_true(modern.assignable_physical_ports_count() is Null)
  let partial = parse_resource(uri, {
    "AssignablePhysicalNetworkPorts@odata.count": null, "AssignablePhysicalPorts": [],
    "Links": { "AssignablePhysicalPorts@odata.count": 12 },
  }).network_device_function()
  assert_true(partial.assignable_physical_network_ports_count() is Null)
  assert_true(partial.assignable_physical_ports_count() is Missing)
}

///|
test "saved function limits preserve direction and four independent rates" {
  let wire = @json.parse(
    (
      #|{"Limits":[{"Direction":"Egress","BurstBytesPerSecond":9007199254740993,
      #| "SustainedBytesPerSecond":800,"BurstPacketsPerSecond":36,"SustainedPacketsPerSecond":24},
      #| null,{"Direction":"FutureDirection","BurstBytesPerSecond":0,"SustainedPacketsPerSecond":null},{}]}
    ),
    preserve_number_repr=true,
  )
  let device = parse_resource("/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1", wire).network_device_function()
  guard device.limits() is Value([Value(a), Null, Value(b), Value(c)]) else {
    fail("expected four saved rows")
  }
  assert_true(a.direction is Value("Egress"))
  assert_true(a.burst_bytes_per_second is Value(9007199254740993L))
  assert_true(a.sustained_bytes_per_second is Value(800L))
  assert_true(a.burst_packets_per_second is Value(36L))
  assert_true(a.sustained_packets_per_second is Value(24L))
  assert_true(b.direction is Value("FutureDirection") && b.burst_bytes_per_second is Value(0L))
  assert_true(b.sustained_packets_per_second is Null && b.burst_packets_per_second is Missing)
  assert_true(c.direction is Missing && c.sustained_bytes_per_second is Missing)
}

///|
test "saved function limits distinguish omitted, null and empty arrays" {
  let limits = fn(body : Json) raise {
    parse_resource("/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1", body).network_device_function().limits()
  }
  assert_true(limits({ "SustainedBytesPerSecond": 800 }) is Missing)
  assert_true(limits({ "Limits": null }) is Null)
  assert_true(limits({ "Limits": [] }) is Value([]))
  guard limits({ "Limits": [{ "Direction": null }] }) is Value([Value(row)]) else {
    fail("expected an entry with null direction")
  }
  assert_true(row.direction is Null && row.sustained_bytes_per_second is Missing)
}

///|
test "saved virtual function allocation preserves the reported integer" {
  let body = @json.parse(
    (
      #|{"VirtualFunctionAllocation":9007199254740993,"MaxVirtualFunctions":8,"VirtualFunctionsEnabled":false}
    ),
    preserve_number_repr=true,
  )
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
  let device = parse_resource(uri, body).network_device_function()
  assert_true(device.virtual_function_allocation() is Value(9007199254740993L))
  assert_true(device.max_virtual_functions is Value(8L))
  assert_true(device.virtual_functions_enabled is Value(false))
}

///|
test "saved virtual function allocation distinguishes zero, null and absence" {
  let allocation = fn(body : Json) raise {
    let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/2"
    parse_resource(uri, body).network_device_function().virtual_function_allocation()
  }
  assert_true(allocation({ "VirtualFunctionAllocation": 0 }) is Value(0L))
  assert_true(allocation({ "VirtualFunctionAllocation": null }) is Null)
  assert_true(allocation({ "MaxVirtualFunctions": 64, "VirtualFunctionsEnabled": true }) is Missing)
}

///|
test "saved InfiniBand MTU preserves independent ordered byte sizes" {
  let body = @json.parse(
    (
      #|{"InfiniBand":{"MTUSize":9007199254740993,"SupportedMTUSizes":[4096,null,0,4096,9007199254740995]},
      #| "Ethernet":{"MTUSize":1500},"MaxFrameSize":9216}
    ),
    preserve_number_repr=true,
  )
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
  let device = parse_resource(uri, body).network_device_function()
  guard device.infiniband_mtu() is Value(ib) else { fail("expected saved InfiniBand data") }
  assert_true(ib.mtu_size_bytes is Value(9007199254740993L))
  assert_true(ib.supported_mtu_sizes_bytes is Value([Value(4096L), Null, Value(0L), Value(4096L), Value(9007199254740995L)]))
}

///|
test "saved InfiniBand MTU distinguishes omitted, null and empty reports" {
  let read = fn(body : Json) raise {
    let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
    parse_resource(uri, body).network_device_function().infiniband_mtu()
  }
  assert_true(read({ "Ethernet": { "MTUSize": 1500 }, "MaxFrameSize": 9216 }) is Missing)
  assert_true(read({ "InfiniBand": null }) is Null)
  guard read({ "InfiniBand": {}, "Ethernet": { "MTUSize": 1500 } }) is Value(absent) else {
    fail("expected empty InfiniBand object")
  }
  assert_true(absent.mtu_size_bytes is Missing && absent.supported_mtu_sizes_bytes is Missing)
  guard read({ "InfiniBand": { "MTUSize": null, "SupportedMTUSizes": [] } }) is Value(empty) else {
    fail("expected an empty supported list")
  }
  assert_true(empty.mtu_size_bytes is Null && empty.supported_mtu_sizes_bytes is Value([]))
  guard read({ "InfiniBand": { "MTUSize": 0, "SupportedMTUSizes": null } }) is Value(zero) else {
    fail("expected a reported zero")
  }
  assert_true(zero.mtu_size_bytes is Value(0L) && zero.supported_mtu_sizes_bytes is Null)
}

///|
test "saved Ethernet function MTU preserves both exact integer reports" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
  let body = @json.parse(
    (
      #|{"Ethernet":{"MTUSize":9007199254740995,"MTUSizeMaximum":9007199254740993},
      #| "InfiniBand":{"MTUSize":2048,"SupportedMTUSizes":[4096]},"MaxFrameSize":9216}
    ),
    preserve_number_repr=true,
  )
  let device = parse_resource(uri, body).network_device_function()
  guard device.ethernet_mtu() is Value(ethernet) else { fail("expected saved Ethernet MTU") }
  assert_true(ethernet.mtu_size_bytes is Value(9007199254740995L))
  assert_true(ethernet.mtu_size_maximum_bytes is Value(9007199254740993L))
}

///|
test "saved Ethernet function MTU distinguishes zero, missing and null" {
  let read = fn(body : Json) raise {
    let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/2"
    parse_resource(uri, body).network_device_function().ethernet_mtu()
  }
  assert_true(read({ "InfiniBand": { "MTUSize": 2048 } }) is Missing)
  assert_true(read({ "Ethernet": null }) is Null)
  guard read({ "Ethernet": {}, "MTUSize": 1500, "MTUSizeMaximum": 9000 }) is Value(empty) else {
    fail("expected empty Ethernet object")
  }
  assert_true(empty.mtu_size_bytes is Missing && empty.mtu_size_maximum_bytes is Missing)
  guard read({ "Ethernet": { "MTUSize": 0, "MTUSizeMaximum": null } }) is Value(a) else {
    fail("expected a configured zero")
  }
  assert_true(a.mtu_size_bytes is Value(0L) && a.mtu_size_maximum_bytes is Null)
  guard read({ "Ethernet": { "MTUSize": null, "MTUSizeMaximum": 0 } }) is Value(b) else {
    fail("expected a maximum of zero")
  }
  assert_true(b.mtu_size_bytes is Null && b.mtu_size_maximum_bytes is Value(0L))
}

///|
test "saved Ethernet additional protocols preserve reported entries" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1"
  let device = parse_resource(uri, {
    "NetDevFuncCapabilities": ["Ethernet"],
    "Ethernet": {
      "AdditionalProtocols": ["RoCE", "FutureProtocol", null, "", "RoCE"],
    },
  }).network_device_function()
  assert_true(
    device.ethernet_additional_protocols()
    is Value([Value("RoCE"), Value("FutureProtocol"), Null, Value(""), Value("RoCE")]),
  )
  assert_true(device.capabilities is Value([Value("Ethernet")]))
}

///|
test "saved Ethernet additional protocols distinguish missing, null and empty" {
  let read = fn(body : Json) raise {
    let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/2"
    parse_resource(uri, body).network_device_function().ethernet_additional_protocols()
  }
  assert_true(read({ "NetDevFuncCapabilities": ["Ethernet"] }) is Missing)
  assert_true(read({ "Ethernet": null }) is Null)
  assert_true(read({
    "Ethernet": {}, "AdditionalProtocols": ["iSCSI"],
    "InfiniBand": { "AdditionalProtocols": ["RoCE"] },
  }) is Missing)
  assert_true(read({ "Ethernet": { "AdditionalProtocols": null } }) is Null)
  assert_true(read({ "Ethernet": { "AdditionalProtocols": [] } }) is Value([]))
}
