///|
/// Keep missing/null distinct in output. Never print hardware identifiers or raw JSON.
fn[T] count(field : @moonredfish.Field[Array[T]]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(items) => items.length().to_string()
  }
}

///|
fn[T : Show] field_text(field : @moonredfish.Field[T]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(value) => value.to_string()
  }
}

///|
fn offline_compute_inventory() -> Unit raise @moonredfish.RedfishError {
  let fixtures : Array[(Json, Array[Json])] = [
    (
      {
        "ProcessorSummary": { "Count": 2, "LogicalProcessorCount": 64 },
        "MemorySummary": {
          "TotalSystemMemoryGiB": 192.5,
          "TotalSystemPersistentMemoryGiB": 32.25,
        },
      },
      [
        { "TotalCores": 32, "TotalEnabledCores": 24 },
        { "TotalCores": 32, "TotalEnabledCores": 8 },
      ],
    ),
    ({ "ProcessorSummary": { "Count": 1 } }, [{ "TotalCores": 16 }]),
  ]
  for index, fixture in fixtures {
    let (system_body, processors) = fixture
    let system_number = index + 1
    let path = "/redfish/v1/Systems/demo-\{system_number}"
    let system = @moonredfish.parse_resource(path, system_body).system_info()
    println("offline synthetic system \{system_number}")
    println(
      "  physical processors=\{field_text(system.processor_count)}, logical processors=\{field_text(system.logical_processor_count)}",
    )
    println(
      "  memory (GiB) volatile=\{field_text(system.total_memory_gib)}, persistent=\{field_text(system.total_persistent_memory_gib)}",
    )
    for index, body in processors {
      let processor_number = index + 1
      let processor = @moonredfish.parse_resource(
        "\{path}/Processors/\{processor_number}",
        body,
      ).processor()
      println(
        "  processor \{processor_number} total cores=\{field_text(processor.total_cores)}, enabled cores=\{field_text(processor.total_enabled_cores)}",
      )
    }
  }
}

///|
fn offline_network_inventory() -> Unit raise @moonredfish.RedfishError {
  let base = "/redfish/v1/Systems/demo/EthernetInterfaces"
  let first = base + "/1"
  let second = base + "/2"
  let absent = base + "/unavailable"
  let disconnected = base + "/3"
  let unreported = base + "/4"
  let inventory : Map[String, Json] = Map([
    (first, { "MTUSize": 1500, "SpeedMbps": 2500 }),
    (second, { "MTUSize": 9000, "SpeedMbps": 10000 }),
    (disconnected, { "MTUSize": 9000, "SpeedMbps": 0 }),
    (unreported, { "MTUSize": null }),
  ])
  let ports : Array[Json] = [
    {
      "LinkStatus": "LinkUp",
      "CurrentSpeedGbps": 2.5,
      "Links": {
        "EthernetInterfaces": [
          { "@odata.id": Json::string(second) },
          { "@odata.id": Json::string(absent) },
          { "@odata.id": Json::string(first) },
        ],
      },
    },
    {
      "LinkStatus": "LinkDown",
      "CurrentSpeedGbps": 0,
      "Links": {
        "EthernetInterfaces": [{ "@odata.id": Json::string(disconnected) }],
      },
    },
    {
      "CurrentSpeedGbps": null,
      "Links": {
        "EthernetInterfaces": [{ "@odata.id": Json::string(unreported) }],
      },
    },
  ]
  for index, port_body in ports {
    let port_number = index + 1
    let port = @moonredfish.parse_resource(
      "/redfish/v1/Chassis/demo/NetworkAdapters/1/Ports/\{port_number}",
      port_body,
    ).port()
    let advertised = port.ethernet_interface_links()
    let interfaces : Array[@moonredfish.EthernetInterface] = []
    let unavailable : Array[String] = []
    for uri in advertised.value().unwrap_or([]) {
      match inventory.get(uri) {
        Some(body) =>
          interfaces.push(
            @moonredfish.parse_resource(uri, body).ethernet_interface(),
          )
        None => unavailable.push(uri)
      }
    }
    println("offline synthetic network port \{port_number}")
    println(
      "  port link status=\{field_text(port.link_status)}, current speed (Gbps)=\{field_text(port.current_speed_gbps)}",
    )
    for ethernet in interfaces {
      println(
        "  interface \{ethernet.resource.uri}: MTU (bytes)=\{field_text(ethernet.mtu_size_bytes)}, speed (Mbps)=\{field_text(ethernet.speed_mbps)}",
      )
    }
    for uri in unavailable {
      println("  interface \{uri}: unavailable in fixture")
    }
    println(
      "  advertised interfaces=\{count(advertised)}, read=\{interfaces.length()}, unavailable=\{unavailable.length()}",
    )
  }
}

///|
async fn inventory(client : @moonredfish.Client) -> Unit {
  for system in client.systems() {
    let info = system.system_info()
    let cores = match info.processor_count {
      Missing => "missing"
      Null => "null"
      Value(value) => value.to_string()
    }
    println(
      "system: processor_count=\{cores}, processors=\{count(client.processors(system))}, memory=\{count(client.memory(system))}",
    )
  }
  for chassis in client.chassis() {
    ignore(chassis.chassis_info())
    match client.thermal(chassis) {
      Missing => println("legacy thermal: missing")
      Null => println("legacy thermal: null")
      Value(thermal) =>
        println(
          "legacy thermal: temperatures=\{count(thermal.temperatures)}, fans=\{count(thermal.fans)}",
        )
    }
    match client.power(chassis) {
      Missing => println("legacy power: missing")
      Null => println("legacy power: null")
      Value(power) =>
        println(
          "legacy power: supplies=\{count(power.power_supplies)}, controls=\{count(power.power_control)}",
        )
    }
    println("sensors: \{count(client.sensors(chassis))}")
    match client.thermal_subsystem(chassis) {
      Missing => println("thermal subsystem: missing")
      Null => println("thermal subsystem: null")
      Value(subsystem) =>
        println("modern fans: \{count(client.fans(subsystem))}")
    }
    match client.power_subsystem(chassis) {
      Missing => println("power subsystem: missing")
      Null => println("power subsystem: null")
      Value(subsystem) =>
        println("modern supplies: \{count(client.power_supplies(subsystem))}")
    }
  }
  for manager in client.managers() {
    ignore(manager.manager_info())
  }
}

///|
async fn main {
  let args = @env.args()
  if args.length() == 1 {
    // Safe default: synthetic data only; no network or credentials.
    let thermal = @moonredfish.parse_resource(
      "/redfish/v1/Chassis/demo/Thermal",
      { "Temperatures": [{ "ReadingCelsius": 0 }], "Fans": null },
    ).thermal()
    println(
      "offline synthetic thermal: temperatures=\{count(thermal.temperatures)}, fans=\{count(thermal.fans)}",
    )
    guard thermal.temperatures is Value(temperatures) else {
      fail("missing synthetic data")
    }
    match temperatures[0].reading_celsius {
      Missing => println("temperature: missing")
      Null => println("temperature: null")
      Value(value) => println("temperature: \{value} Celsius")
    }
    offline_compute_inventory()
    offline_network_inventory()
  } else {
    guard args.length() == 2 else {
      fail("usage: hardware [https://authorized-bmc.example.invalid]")
    }
    let ca_file = @env.get_env_var("REDFISH_CA_FILE")
    let client = @moonredfish.Client::new(args[1], ca_file?)
    match
      (
        @env.get_env_var("REDFISH_USERNAME"),
        @env.get_env_var("REDFISH_PASSWORD"),
      ) {
      (None, None) => inventory(client)
      (Some(username), Some(password)) if !username.is_empty() &&
        !password.is_empty() =>
        client.with_session(username, password, inventory)
      _ =>
        fail(
          "supply both nonempty REDFISH_USERNAME and REDFISH_PASSWORD, or neither",
        )
    }
  }
}
