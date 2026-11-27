///|
fn[T : Show] text(field : @moonredfish.Field[T]) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(v) => v.to_string()
  }
}

///|
fn reported_string(field : @moonredfish.Field[String]) -> String {
  match field {
    Value(s) => Json::string(s).stringify()
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn port_status(field : @moonredfish.Field[@moonredfish.Health]) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(s) =>
      "State=\{reported_string(s.state)} | Health=\{reported_string(s.health)} | HealthRollup=\{reported_string(s.health_rollup)}"
  }
}

///|
fn[T : Show] reported_numbers(
  field : @moonredfish.Field[Array[@moonredfish.Field[T]]],
) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(values) => "[" + values.map(text).join(", ") + "]"
  }
}

///|
fn[T] print_capabilities(
  rows : @moonredfish.Field[Array[@moonredfish.Field[T]]],
  render : (T) -> String,
) -> Unit {
  match rows {
    Missing => println("  capabilities: not reported")
    Null => println("  capabilities: null")
    Value([]) => println("  capabilities: []")
    Value(entries) =>
      for entry in entries {
        match entry {
          Value(row) => println("  " + render(row))
          Null => println("  capability: null")
          Missing => println("  capability: not reported")
        }
      }
  }
}

///|
fn print_adapter_capabilities(adapter : @moonredfish.NetworkAdapter) -> Unit raise @moonredfish.RedfishError {
  match adapter.port_aggregation() {
    Missing => println("PortAggregation: not reported")
    Null => println("PortAggregation: null")
    Value(a) => {
      println("AggregationEnabled=\{text(a.aggregation_enabled)}")
      println("ConfiguredAggregatedPorts=\{text(a.configured_aggregated_ports)}")
      println("ConfiguredPhysicalPortsPerAggregation=\{text(a.configured_physical_ports_per_aggregation)}")
      println("TotalPhysicalPorts=\{text(a.total_physical_ports)}")
    }
  }
  match adapter.port_splitting() {
    Missing => println("PortSplitting: not reported")
    Null => println("PortSplitting: null")
    Value(s) => {
      println("MaximumSubports=\{text(s.maximum_subports)}")
      println("MaximumSubportsPerPort=\{text(s.maximum_subports_per_port)}")
    }
  }
}

///|
fn print_adapter_controllers(adapter : @moonredfish.NetworkAdapter) -> Unit raise @moonredfish.RedfishError {
  match adapter.controllers() {
    Missing => println("Controllers: not reported")
    Null => println("Controllers: null")
    Value([]) => println("Controllers: []")
    Value(rows) =>
      for index, row in rows {
        match row {
          Missing => println("Controllers[\{index}]: not reported")
          Null => println("Controllers[\{index}]: null")
          Value(c) => {
            let counts = match c.controller_capabilities {
              Missing => "ControllerCapabilities: not reported"
              Null => "ControllerCapabilities: null"
              Value(v) => "NetworkPortCount=\{text(v.network_port_count)} | NetworkDeviceFunctionCount=\{text(v.network_device_function_count)}"
            }
            println("Controllers[\{index}] FirmwarePackageVersion=\{reported_string(c.firmware_package_version)} | \{counts}")
          }
        }
      }
  }
}

///|
fn print_function_limits(device : @moonredfish.NetworkDeviceFunction) -> Unit raise @moonredfish.RedfishError {
  match device.limits() {
    Missing => println("Limits: not reported")
    Null => println("Limits: null")
    Value([]) => println("Limits: []")
    Value(rows) =>
      for index, entry in rows {
        match entry {
          Missing => println("Limits[\{index}]: not reported")
          Null => println("Limits[\{index}]: null")
          Value(row) => {
            let burst = "burst B/s=\{text(row.burst_bytes_per_second)} | burst packets/s=\{text(row.burst_packets_per_second)}"
            let sustained = "sustained B/s=\{text(row.sustained_bytes_per_second)} | sustained packets/s=\{text(row.sustained_packets_per_second)}"
            println("Limits[\{index}] Direction=\{reported_string(row.direction)} | \{burst} | \{sustained}")
          }
        }
      }
  }
}

///|
fn[T] print_link_configuration_rows(
  configurations : @moonredfish.Field[Array[@moonredfish.Field[T]]],
  render : (T) -> String,
) -> Unit {
  match configurations {
    Missing => println("LinkConfiguration: not reported")
    Null => println("LinkConfiguration: null")
    Value([]) => println("LinkConfiguration: []")
    Value(rows) =>
      for index, entry in rows {
        match entry {
          Missing => println("LinkConfiguration[\{index}]: not reported")
          Null => println("LinkConfiguration[\{index}]: null")
          Value(row) => println("LinkConfiguration[\{index}] \{render(row)}")
        }
      }
  }
}

///|
fn configured_pairs(
  pairs : @moonredfish.Field[Array[@moonredfish.Field[@moonredfish.ConfiguredNetworkLink]]],
) -> String {
  match pairs {
    Missing => "not reported"
    Null => "null"
    Value(items) => {
      let entries = items.map(item => {
        match item {
          Missing => "not reported"
          Null => "null"
          Value(pair) => "(per-lane Gbit/s=\{text(pair.speed_gbps_per_lane)}, width=\{text(pair.configured_width)})"
        }
      })
      "[" + entries.join(", ") + "]"
    }
  }
}

///|
async fn main {
  let args = @env.args()
  let mode = args.get(1).unwrap_or("")
  if mode == "--controller-firmware-json" {
    guard args is [_, _, path, owner] else {
      fail("usage: port_speeds --controller-firmware-json ARCHIVE ADAPTER_URI")
    }
    let archive = @snapshot_archive.load(path, "controller firmware")
    println(controller_firmware_json(archive.resources, owner).stringify())
    return
  }
  let port_report = match mode {
    "--port-capabilities-json" => Some("port capabilities")
    "--port-fc-connection-type" => Some("port Fibre Channel connection type")
    "--port-width" => Some("port width")
    "--port-configured-links" => Some("port configured links")
    "--port-auto-speed-negotiation" => Some("port speed autonegotiation")
    "--port-flow-control" => Some("port flow control")
    "--port-ethernet-settings" => Some("port Ethernet settings")
    _ => None
  }
  if port_report is Some(label) {
    guard args is [_, _, path, owner] else {
      fail("usage: port_speeds \{mode} ARCHIVE PORT_URI")
    }
    let archive = @snapshot_archive.load(path, label)
    guard archive.resources.get(owner) is Some(body) else { fail("port missing from archive") }
    let port = @moonredfish.parse_resource(owner, body).port()
    match mode {
      "--port-capabilities-json" => println(port_capabilities_json(port).stringify())
      "--port-fc-connection-type" =>
        println("FibreChannel.PortConnectionType=\{reported_string(port.fibre_channel_connection_type())}")
      "--port-width" => println("Width (physical transport links)=\{text(port.width())}")
      "--port-configured-links" => print_link_configuration_rows(port.configured_network_links(), row => {
        "technology=\{reported_string(row.link_network_technology)} | ConfiguredNetworkLinks=\{configured_pairs(row.configured_network_links)}"
      })
      "--port-auto-speed-negotiation" => print_link_configuration_rows(port.auto_speed_negotiation(), row => {
        let flags = "capable=\{text(row.auto_speed_negotiation_capable)} | enabled=\{text(row.auto_speed_negotiation_enabled)}"
        "technology=\{reported_string(row.link_network_technology)} | \{flags}"
      })
      "--port-ethernet-settings" => {
        println("Ethernet.EEEEnabled (Energy-Efficient Ethernet)=\{text(port.eee_enabled())}")
        println("Ethernet.LLDPEnabled (port setting)=\{text(port.lldp_enabled())}")
      }
      _ => {
        println("Ethernet.FlowControlConfiguration (local)=\{reported_string(port.flow_control_configuration())}")
        println("Ethernet.FlowControlStatus (negotiated)=\{reported_string(port.flow_control_status())}")
      }
    }
    return
  }
  let function_report = match mode {
    "--function-capabilities-json" => Some("network function capabilities")
    "--assignable-port-counts" => Some("assignable port counts")
    "--function-limits" => Some("function limits")
    "--ethernet-protocols" => Some("Ethernet protocol support")
    "--ethernet-mtu" => Some("Ethernet MTU")
    "--infiniband-mtu" => Some("InfiniBand MTU")
    "--virtual-functions" => Some("virtual functions")
    _ => None
  }
  if function_report is Some(label) {
    guard args is [_, _, path, owner] else {
      fail("usage: port_speeds \{mode} ARCHIVE FUNCTION_URI")
    }
    let archive = @snapshot_archive.load(path, label)
    guard archive.resources.get(owner) is Some(body) else { fail("network function missing from archive") }
    let device = @moonredfish.parse_resource(owner, body).network_device_function()
    match mode {
      "--function-capabilities-json" => println(function_capabilities_json(device).stringify())
      "--ethernet-protocols" => {
        let protocols = match device.ethernet_additional_protocols() {
          Missing => "not reported"
          Null => "null"
          Value(items) => "[" + items.map(reported_string).join(", ") + "]"
        }
        println("Ethernet.AdditionalProtocols (hardware/firmware support)=\{protocols}")
      }
      "--ethernet-mtu" =>
        match device.ethernet_mtu() {
          Missing => println("Ethernet: not reported")
          Null => println("Ethernet: null")
          Value(ethernet) => {
            println("Ethernet.MTUSize (hardware boot default, bytes)=\{text(ethernet.mtu_size_bytes)}")
            println("Ethernet.MTUSizeMaximum (supported maximum, bytes)=\{text(ethernet.mtu_size_maximum_bytes)}")
          }
        }
      "--infiniband-mtu" =>
        match device.infiniband_mtu() {
          Missing => println("InfiniBand: not reported")
          Null => println("InfiniBand: null")
          Value(ib) => {
            println("InfiniBand.MTUSize (bytes)=\{text(ib.mtu_size_bytes)}")
            println("InfiniBand.SupportedMTUSizes (bytes)=\{reported_numbers(ib.supported_mtu_sizes_bytes)}")
          }
        }
      "--virtual-functions" => {
        println("VirtualFunctionAllocation=\{text(device.virtual_function_allocation())}")
        println("MaxVirtualFunctions=\{text(device.max_virtual_functions)}")
        println("VirtualFunctionsEnabled=\{text(device.virtual_functions_enabled)}")
      }
      "--function-limits" => print_function_limits(device)
      _ => {
        println("AssignablePhysicalNetworkPorts@odata.count=\{text(device.assignable_physical_network_ports_count())}")
        println("AssignablePhysicalPorts@odata.count (legacy)=\{text(device.assignable_physical_ports_count())}")
      }
    }
    return
  }
  let (path, owner, capabilities_only) = match args {
    [_, "--adapter-capabilities", path, owner] => (path, owner, true)
    [_, "--adapter-capabilities", ..] => fail("usage: port_speeds --adapter-capabilities ARCHIVE ADAPTER_URI")
    [_, path, owner] => (path, owner, false)
    _ => fail("usage: port_speeds ARCHIVE ADAPTER_URI")
  }
  let archive = @snapshot_archive.load(path, "port speeds")
  if capabilities_only {
    guard archive.resources.get(owner) is Some(body) else { fail("adapter missing from archive") }
    let adapter = @moonredfish.parse_resource(owner, body).network_adapter()
    print_adapter_capabilities(adapter)
    print_adapter_controllers(adapter)
    println("SKU=\{reported_string(adapter.sku())}")
    println("LLDPEnabled (adapter)=\{text(adapter.lldp_enabled())}")
    return
  }
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let adapter = client.get(owner).network_adapter()
  let legacy = adapter.network_ports(client)
  for port in legacy.items.value().unwrap_or([]) {
    println(
      "NetworkPort \{port.resource.uri} | current Mbps=\{text(port.current_link_speed_mbps)} | maximum configurable MTU (bytes)=\{text(port.port_maximum_mtu_bytes())}",
    )
    println(
      "  MaxFrameSize (bytes)=\{text(port.max_frame_size_bytes())} | SignalDetected=\{text(port.signal_detected())}",
    )
    println(
      "  configured link technology=\{reported_string(port.active_link_technology())} | configured flow control=\{reported_string(port.flow_control_configuration())} | negotiated flow control=\{reported_string(port.flow_control_status())}",
    )
    print_capabilities(port.supported_link_capabilities(), row => {
      "technology=\{text(row.link_network_technology)} | capable Mbps=\{reported_numbers(row.capable_link_speed_mbps)}"
    })
  }
  if legacy.collection_error() is Some(err) {
    println(err.to_string())
  }
  let modern = adapter.ports(client)
  for port in modern.items.value().unwrap_or([]) {
    println(
      "Port \{port.resource.uri} | current Gbps=\{text(port.current_speed_gbps)} | maximum Gbps=\{text(port.max_speed_gbps())}",
    )
    println(
      "  MaxFrameSize (bytes)=\{text(port.max_frame_size_bytes())} | SignalDetected=\{text(port.signal_detected())}",
    )
    let id = match port.resource.id {
      Some(s) => Json::string(s).stringify()
      None => "not reported"
    }
    println(
      "  resource Id=\{id} | physical PortId=\{reported_string(port.port_id())} | PortMedium=\{reported_string(port.port_medium())} | PortProtocol=\{reported_string(port.port_protocol())}",
    )
    println(
      "  desired LinkState=\{reported_string(port.link_state())} | reported LinkStatus=\{reported_string(port.link_status)}",
    )
    println(
      "  current LinkNetworkTechnology=\{reported_string(port.link_network_technology())}",
    )
    println("  port Status: \{port_status(port.status())}")
    print_capabilities(port.link_configuration(), row => {
      "technology=\{text(row.link_network_technology)} | capable Gbps=\{reported_numbers(row.capable_link_speed_gbps)}"
    })
  }
  if modern.collection_error() is Some(err) {
    println(err.to_string())
  }
}
