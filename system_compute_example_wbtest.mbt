///|
async fn print_system_compute_inventory(client : Client) -> Unit {
  for resource in client.systems() {
    let system = resource.system_info()
    println("System \{resource.uri}")
    let processors = system.processors(client)
    for processor in processors.items.value().unwrap_or([]) {
      if processor.processor_type is Value("CPU") {
        let model = processor.model.value().unwrap_or("unknown")
        let cores = processor.total_cores
          .value()
          .map(n => n.to_string())
          .unwrap_or("unknown")
        println("  CPU \{processor.resource.uri} model=\{model} cores=\{cores}")
      }
    }
    if processors.collection_error() is Some(error) {
      println("  processors \{error.to_string()}")
    }
    let memory = system.memory(client)
    for dimm in memory.items.value().unwrap_or([]) {
      let slot = dimm.device_locator.value().unwrap_or("unknown")
      let capacity = dimm.capacity_mib
        .value()
        .map(n => n.to_string())
        .unwrap_or("unknown")
      println("  DIMM location=\{slot} capacity_MiB=\{capacity}")
    }
    if memory.collection_error() is Some(error) {
      println("  memory \{error.to_string()}")
    }
  }
}

///|
async test "print CPU and DIMM inventory from an advertised system" {
  let client = system_compute_fixture(
    [],
    missing="/redfish/v1/Systems/node-4/Processors/5",
  )
  print_system_compute_inventory(client)
}
