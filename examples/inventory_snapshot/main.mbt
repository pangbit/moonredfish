///|
fn[T : Show] reported(field : @moonredfish.Field[T]) -> String {
  match field {
    Value(value) => value.to_string()
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn reported_health(status : @moonredfish.Field[@moonredfish.Health]) -> String {
  match status {
    Value(value) => reported(value.health)
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn[T] readable(result : @moonredfish.TypedCollection[T]) -> Array[T] {
  if result.collection_error() is Some(error) {
    println(error.to_string())
  }
  result.items.value().unwrap_or([])
}

///|
async fn main {
  let client = @moonredfish.Client::from_inventory(inventory_snapshot())
  let root = client.service_root()
  for system in readable(client.list_systems(root)) {
    println("System " + system.resource.uri)
    for cpu in readable(system.processors(client)) {
      if cpu.processor_type is Value("CPU") {
        println(
          "  CPU \{reported(cpu.model)} cores=\{reported(cpu.total_cores)}",
        )
      }
    }
    for dimm in readable(system.memory(client)) {
      println(
        "  DIMM \{reported(dimm.device_locator)} capacity_MiB=\{reported(dimm.capacity_mib)}",
      )
    }
    for card in readable(system.pcie_devices(client)) {
      println("  PCIe device " + card.resource.uri)
      for func in readable(card.pcie_functions(client)) {
        println("    PCIe function " + func.resource.uri)
        for disk in readable(func.drives(client)) {
          println(
            "      drive \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())}",
          )
        }
      }
    }
    for storage in client.storage(system.resource).value().unwrap_or([]) {
      for volume in readable(storage.volumes(client)) {
        println("  Volume \{volume.resource.uri} \{reported(volume.raid_type)}")
        for disk in readable(volume.drives(client)) {
          println(
            "    member \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())}",
          )
        }
        for disk in readable(volume.dedicated_spare_drives(client)) {
          println(
            "    spare \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())}",
          )
        }
        for controller in readable(volume.controllers(client)) {
          println(
            "    controller \{reported(controller.model)} firmware=\{reported(controller.firmware_version)}",
          )
        }
      }
    }
  }
  for chassis in readable(client.list_chassis(root)) {
    if chassis.status is Value(status) {
      println(
        "Chassis \{chassis.resource.uri} health=\{reported(status.health)}",
      )
    }
    if client.power_subsystem(chassis.resource) is Value(power) {
      for supply in readable(client.list_power_supplies(power)) {
        println(
          "  PSU \{reported(supply.id)} rated_W=\{reported(supply.power_capacity_watts)} health=\{reported_health(supply.status)}",
        )
      }
    }
    if client.thermal_subsystem(chassis.resource) is Value(thermal) {
      let inventory = client.list_fans(thermal)
      let fans_by_uri : Map[String, @moonredfish.Fan] = Map([])
      for fan in readable(inventory) {
        if fan.resource is Some(source) {
          fans_by_uri[source.uri] = fan
        }
        let speed = match fan.speed_percent {
          Value(excerpt) => reported(excerpt.reading)
          Missing => "not reported"
          Null => "null"
        }
        println(
          "  Fan \{reported(fan.id)} speed_percent=\{speed} health=\{reported_health(fan.status)}",
        )
      }
      for group in thermal.fan_redundancy().value().unwrap_or([]) {
        println(
          "  Fan group \{reported(group.group_name)} health=\{reported_health(group.status)}",
        )
        match group.member_links {
          Missing => println("    members not reported")
          Null => println("    members null")
          Value([]) => println("    no declared members")
          Value(uris) =>
            for uri in uris {
              let observation = match fans_by_uri.get(uri) {
                Some(fan) => "health=" + reported_health(fan.status)
                None =>
                  match inventory.failures.get(uri) {
                    Some(@moonredfish.HttpStatus(code)) =>
                      "HTTP " + code.to_string()
                    Some(@moonredfish.DetailedHttpStatus(info)) =>
                      "HTTP " + info.status.to_string()
                    Some(_) => "unreadable"
                    None => "not returned by fan inventory"
                  }
              }
              println("    \{uri} \{observation}")
            }
        }
      }
    }
    for sensor in readable(chassis.sensors(client)) {
      println(
        "  \{reported(sensor.reading_type)} \{reported(sensor.reading)} \{reported(sensor.reading_units)}",
      )
    }
    for service in readable(client.list_log_services(chassis.resource)) {
      println("  Log " + service.resource.uri)
      for entry in readable(service.entries(client)) {
        println(
          "    created=\{reported(entry.created)} severity=\{reported(entry.severity)} \{reported(entry.message)}",
        )
      }
    }
  }
}
