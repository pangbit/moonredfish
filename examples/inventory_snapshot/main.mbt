///|
fn[T : Show] reported(field : @moonredfish.Field[T]) -> String {
  match field {
    Value(value) => value.to_string()
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn reported_metric_text(field : @moonredfish.Field[String]) -> String {
  match field {
    Value(value) => Json::string(value).stringify()
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn reported_reading(
  field : @moonredfish.Field[@moonredfish.SensorReading],
) -> String {
  match field {
    Value(excerpt) => reported(excerpt.reading)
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
fn reported_health_rollup(
  status : @moonredfish.Field[@moonredfish.Health],
) -> String {
  match status {
    Value(value) => reported(value.health_rollup)
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn reported_nullable_names(
  names : @moonredfish.Field[Array[@moonredfish.Field[String]]],
) -> String {
  match names {
    Missing => "not reported"
    Null => "null"
    Value(values) =>
      "[" +
      values
      .map(name => {
        match name {
          Value(value) => Json::string(value).stringify()
          Missing | Null => "null"
        }
      })
      .join(",") +
      "]"
  }
}

///|
fn[T] readable(
  result : @moonredfish.TypedCollection[T],
  error_prefix~ : String = "",
) -> Array[T] {
  if result.collection_error() is Some(error) {
    println(error_prefix + error.to_string())
  }
  result.items.value().unwrap_or([])
}

///|
fn print_redundancy_groups(
  kind : String,
  groups : @moonredfish.Field[Array[@moonredfish.RedundantGroup]],
  health_by_uri : Map[String, String],
  failures : Map[String, Error],
) -> Unit {
  for group in groups.value().unwrap_or([]) {
    println(
      "  \{kind} group \{reported(group.group_name)} health=\{reported_health(group.status)}",
    )
    match group.member_links {
      Missing => println("    members not reported")
      Null => println("    members null")
      Value([]) => println("    no declared members")
      Value(uris) =>
        for uri in uris {
          let observation = match (health_by_uri.get(uri), failures.get(uri)) {
            (Some(health), _) => "health=" + health
            (None, Some(error)) => inventory_error(error)
            (None, None) => "not returned by " + kind.to_lower() + " inventory"
          }
          println("    \{uri} \{observation}")
        }
    }
  }
}

///|
fn print_protected_components(
  label : String,
  links : () -> @moonredfish.Field[Array[String]] raise @moonredfish.RedfishError,
  components : Map[String, Array[ComponentMatch]],
) -> Unit {
  try links() catch {
    _ => println("    Protected " + label + " links malformed")
  } noraise {
    Value(uris) =>
      for uri in uris {
        let observation = match components.get(uri) {
          Some(matches) if matches.any(item => item.observation == "read") =>
            "read in this snapshot"
          Some(_) => "unreadable in this snapshot"
          None => "not observed in this snapshot"
        }
        println("    Protected \{label} \{uri}: \{observation}")
      }
    Missing | Null => ()
  }
}

///|
fn print_power_budget(power : @moonredfish.Resource) -> Unit {
  let summary = power.power_subsystem_summary() catch {
    _ => {
      println("  Power budget malformed")
      return
    }
  }
  if summary.capacity_watts is Missing &&
    summary.allocation is Missing &&
    summary.status is Missing {
    return
  }
  println("  Power budget " + summary.resource.uri)
  let (allocated, requested) = match summary.allocation {
    Value(budget) =>
      (reported(budget.allocated_watts), reported(budget.requested_watts))
    Missing => ("not reported", "not reported")
    Null => ("null", "null")
  }
  println(
    "    capacity_W=\{reported(summary.capacity_watts)} allocated_W=\{allocated} requested_W=\{requested}",
  )
  if summary.status is Value(status) {
    println(
      "    state=\{reported(status.state)} health=\{reported(status.health)} health_rollup=\{reported(status.health_rollup)}",
    )
  }
}

///|
fn print_assembly_catalog(
  label : String,
  indentation : String,
  assembly : @moonredfish.Assembly,
) -> Unit {
  println(
    indentation +
    "\{label} \{assembly.resource.uri} reported_count=\{reported(assembly.reported_count)}",
  )
  if assembly.members is Value(parts) {
    for part in parts {
      println(
        indentation +
        "  Part member=\{reported(part.member_id)} model=\{reported(part.model)} part_number=\{reported(part.part_number)} sku=\{reported(part.sku)} health=\{reported_health(part.status)}",
      )
    }
  }
}

///|
async fn print_component_assembly(
  label : String,
  indentation : String,
  read : async () -> @moonredfish.Field[@moonredfish.Assembly],
) -> Unit {
  try read() catch {
    error => println(indentation + label + " " + inventory_error(error))
  } noraise {
    Value(assembly) => print_assembly_catalog(label, indentation, assembly)
    Missing | Null => ()
  }
}

///|
async fn print_component_environment(
  label : String,
  indentation : String,
  read : async () -> @moonredfish.Field[@moonredfish.EnvironmentMetrics],
) -> Unit {
  try read() catch {
    error =>
      println(indentation + label + " environment " + inventory_error(error))
  } noraise {
    Value(metrics) => {
      println(indentation + label + " environment " + metrics.resource.uri)
      println(
        indentation +
        "  temperature_C=\{reported_reading(metrics.temperature_celsius)} total_W=\{reported_reading(metrics.power_watts)}",
      )
    }
    Missing | Null => ()
  }
}

///|
fn reported_health_summary(
  status : @moonredfish.Field[@moonredfish.Health],
) -> String {
  match status {
    Value(value) =>
      "health=\{reported(value.health)} rollup=\{reported(value.health_rollup)} state=\{reported(value.state)}"
    Missing => "health=not reported rollup=not reported state=not reported"
    Null => "health=null rollup=null state=null"
  }
}

///|
fn print_declared_role_uris(
  indentation : String,
  label : String,
  read : () -> @moonredfish.Field[Array[String]] raise @moonredfish.RedfishError,
) -> Unit {
  try read() catch {
    error => println(indentation + label + " " + inventory_error(error))
  } noraise {
    Value(paths) =>
      for path in paths {
        println(indentation + "Declared " + label + " " + path)
      }
    Missing | Null => ()
  }
}

///|
fn print_domain_declarations(
  label : String,
  read : () -> @moonredfish.Field[Array[String]] raise @moonredfish.RedfishError,
) -> Unit {
  print_declared_role_uris("    ", label, read)
}

///|
async fn print_facility_environment(
  label : String,
  read : async () -> @moonredfish.Field[@moonredfish.EnvironmentMetrics],
) -> Unit {
  try read() catch {
    error => println("  " + label + " " + inventory_error(error))
  } noraise {
    Value(metrics) =>
      println(
        "  \{label} \{metrics.resource.uri} temperature_C=\{reported_reading(metrics.temperature_celsius)} humidity_percent=\{reported_reading(metrics.humidity_percent)}",
      )
    Missing | Null => ()
  }
}

///|
fn print_nvme_smart(
  read : () -> @moonredfish.Field[@moonredfish.NvmeSmartMetrics] raise @moonredfish.RedfishError,
) -> Unit {
  try read() catch {
    _ => println("  NVMe SMART malformed")
  } noraise {
    Value(smart) =>
      println(
        "  NVMe SMART percent_used=\{reported(smart.percentage_used)} available_spare_percent=\{reported(smart.available_spare_percent)} media_errors=\{reported(smart.media_and_data_integrity_errors)}",
      )
    Missing | Null => ()
  }
}

///|
fn[T] record_once(
  items : Array[T],
  seen : Map[String, Bool],
  item : T,
  uri : String,
) -> Unit {
  if !seen.contains(uri) {
    seen[uri] = true
    items.push(item)
  }
}

///|
fn print_declared_peer(
  label : String,
  read : () -> @moonredfish.Field[String] raise @moonredfish.RedfishError,
) -> Unit {
  try read() catch {
    error =>
      println(
        "      Declared connected " + label + " " + inventory_error(error),
      )
  } noraise {
    Value(uri) => println("      Declared connected " + label + " " + uri)
    Missing | Null => ()
  }
}

///|
fn print_connectors(
  side : String,
  inventory : @moonredfish.TypedCollection[@moonredfish.CoolantConnector],
) -> Unit {
  for port in readable(inventory) {
    println(
      "    \{side} coolant connector \{port.resource.uri} flow_L_per_min=\{reported_reading(port.flow_liters_per_minute)} heat_removed_kW=\{reported_reading(port.heat_removed_kw)} health=\{reported_health(port.status)}",
    )
    try port.connected_chassis_links() catch {
      error =>
        println("      Declared connected chassis " + inventory_error(error))
    } noraise {
      Value(links) =>
        for uri in links {
          println("      Declared connected chassis " + uri)
        }
      Missing | Null => ()
    }
    print_declared_peer("cooling loop", () => port.connected_cooling_loop_link())
    print_declared_peer("cooling unit", () => port.connected_cooling_unit_link())
  }
}

///|
priv struct CoolingTopologySnapshot {
  by_uri : Map[String, @moonredfish.CoolingUnit]
  failures : Map[String, Error]
}

///|
fn print_chassis_cooling_links(
  chassis : @moonredfish.ChassisInfo,
  snapshot : CoolingTopologySnapshot,
) -> Unit {
  try chassis.cooling_unit_links() catch {
    error => println("  Declared cooling unit links " + inventory_error(error))
  } noraise {
    Value(links) =>
      for uri in links {
        let observation = match
          (snapshot.by_uri.get(uri), snapshot.failures.get(uri)) {
          (Some(unit), _) =>
            "snapshot type=\{reported(unit.equipment_type)} health=\{reported_health(unit.status)}"
          (None, Some(error)) => inventory_error(error)
          (None, None) => "outside this cooling unit snapshot"
        }
        println("  Declared contained cooling unit \{uri} \{observation}")
      }
    Missing | Null => ()
  }
}

///|
fn print_declared_redundancy_group(
  label : String,
  group : @moonredfish.RedundantGroup,
) -> Unit {
  println(
    "    \{label} redundancy group \{reported(group.group_name)} health=\{reported_health(group.status)}",
  )
  for uri in group.member_links.value().unwrap_or([]) {
    println("      declared member " + uri)
  }
}

///|
fn print_declared_redundancy(
  label : String,
  read : () -> @moonredfish.Field[Array[@moonredfish.RedundantGroup]] raise @moonredfish.RedfishError,
) -> Unit {
  try read() catch {
    error => println("    " + label + " redundancy " + inventory_error(error))
  } noraise {
    Value(groups) =>
      for group in groups {
        print_declared_redundancy_group(label, group)
      }
    Missing | Null => ()
  }
}

///|
async fn print_cooling_units(
  client : @moonredfish.Client,
  category : String,
  inventory : @moonredfish.TypedCollection[@moonredfish.CoolingUnit],
  snapshot : CoolingTopologySnapshot,
) -> Unit {
  for uri, error in inventory.failures {
    snapshot.failures[uri] = error
  }
  for unit in readable(inventory) {
    snapshot.by_uri[unit.resource.uri] = unit
    println(
      "  Cooling unit \{unit.resource.uri} collection=\{category} type=\{reported(unit.equipment_type)} health=\{reported_health(unit.status)}",
    )
    println(
      "    cooling_capacity_W=\{reported(unit.cooling_capacity_watts)} rated_thermal_loss_to_air_W=\{reported(unit.rated_thermal_loss_to_air_watts)} model=\{reported(unit.model)} firmware=\{reported(unit.firmware_version)}",
    )
    try unit.chassis_links() catch {
      error =>
        println(
          "    Declared containing chassis links " + inventory_error(error),
        )
    } noraise {
      Value(links) =>
        for uri in links {
          println("    Declared containing chassis " + uri)
        }
      Missing | Null => ()
    }
    try unit.containing_facility_uri() catch {
      error => println("    Cooling unit facility " + inventory_error(error))
    } noraise {
      Value(path) => println("    Declared cooling unit facility " + path)
      Missing | Null => ()
    }
    print_declared_role_uris("    ", "cooling unit manager", () => {
      unit.managing_manager_uris()
    })
    print_declared_redundancy("Cooling unit", () => {
      unit.cooling_unit_redundancy()
    })
    print_declared_redundancy("Coolant connector", () => {
      unit.coolant_connector_redundancy()
    })
    print_declared_redundancy("Filter", () => unit.filter_redundancy())
    print_declared_redundancy("Pump", () => unit.pump_redundancy())
    print_component_assembly("Cooling unit assembly", "    ", async fn() {
      unit.assembly(client)
    })
    print_component_environment("Cooling unit", "    ", async fn() {
      unit.environment_metrics(client)
    })
    try unit.leak_detection(client) catch {
      error =>
        println("    Cooling unit leak detection " + inventory_error(error))
    } noraise {
      Value(summary) => {
        println(
          "    Cooling unit leak detection \{summary.resource.uri} health=\{reported_health(summary.status)}",
        )
        for group in summary.groups.value().unwrap_or([]) {
          println(
            "      Leak group \{reported(group.group_name)} health=\{reported_health(group.status)}",
          )
        }
      }
      Missing | Null => ()
    }
    for filter in readable(unit.filters(client)) {
      println(
        "    Cooling unit filter \{filter.resource.uri} rated_service_hours=\{reported(filter.rated_service_hours)} health=\{reported_health(filter.status)}",
      )
    }
    for pump in readable(unit.pumps(client)) {
      println(
        "    Cooling unit pump \{pump.resource.uri} speed_percent=\{reported_reading(pump.speed_percent)} health=\{reported_health(pump.status)}",
      )
    }
    print_connectors("unit primary", unit.primary_coolant_connectors(client))
    print_connectors(
      "unit secondary",
      unit.secondary_coolant_connectors(client),
    )
    for vessel in readable(unit.reservoirs(client)) {
      println(
        "    Cooling unit reservoir \{vessel.resource.uri} type=\{reported(vessel.reservoir_type)} health=\{reported_health(vessel.status)}",
      )
      println(
        "      capacity_L=\{reported(vessel.capacity_liters)} fluid_level_percent=\{reported_reading(vessel.fluid_level_percent)} level_status=\{reported(vessel.fluid_level_status)} internal_pressure_kPa=\{reported_reading(vessel.internal_pressure_kpa)}",
      )
      print_component_assembly("Reservoir assembly", "      ", async fn() {
        vessel.assembly(client)
      })
      for filter in readable(vessel.filters(client)) {
        println(
          "      Reservoir filter \{filter.resource.uri} service_hours=\{reported(filter.service_hours)} delta_liquid_pressure_kPa=\{reported_reading(filter.delta_liquid_pressure_kpa)}",
        )
      }
    }
  }
}

///|
fn print_power_circuits(
  category : String,
  inventory : @moonredfish.TypedCollection[@moonredfish.Circuit],
) -> Unit {
  for circuit in readable(inventory) {
    println(
      "    Circuit \{circuit.resource.uri} collection=\{category} type=\{reported(circuit.circuit_type)} health=\{reported_health(circuit.status)}",
    )
    println(
      "      nominal_voltage=\{reported(circuit.nominal_voltage)} nominal_frequency_Hz=\{reported(circuit.nominal_frequency_hz)} rated_current_A=\{reported(circuit.rated_current_amps)}",
    )
    try circuit.outlet_links() catch {
      error => println("      Declared outlet links " + inventory_error(error))
    } noraise {
      Value(links) =>
        for uri in links {
          println("      Declared circuit outlet " + uri)
        }
      Missing | Null => ()
    }
    try circuit.measurements() catch {
      error => println("      Circuit measurements " + inventory_error(error))
    } noraise {
      values =>
        if !(values.voltage_volts is Missing &&
          values.current_amps is Missing &&
          values.frequency_hz is Missing &&
          values.power_watts is Missing &&
          values.power_load_percent is Missing &&
          values.energy_kwh is Missing) {
          println(
            "      measured_V=\{reported_reading(values.voltage_volts)} measured_A=\{reported_reading(values.current_amps)} measured_Hz=\{reported_reading(values.frequency_hz)} measured_W=\{reported_reading(values.power_watts)} load_percent=\{reported_reading(values.power_load_percent)} energy_kWh=\{reported_reading(values.energy_kwh)}",
          )
        }
    }
  }
}

///|
fn print_power_outlets(
  inventory : @moonredfish.TypedCollection[@moonredfish.Outlet],
) -> Unit {
  for outlet in readable(inventory) {
    println(
      "    Outlet \{outlet.resource.uri} receptacle=\{reported(outlet.outlet_type)} voltage_type=\{reported(outlet.voltage_type)} health=\{reported_health(outlet.status)}",
    )
    println(
      "      nominal_voltage=\{reported(outlet.nominal_voltage)} phase_wiring=\{reported(outlet.phase_wiring_type)} rated_current_A=\{reported(outlet.rated_current_amps)}",
    )
    try outlet.branch_circuit_link() catch {
      error => println("      Declared outlet branch " + inventory_error(error))
    } noraise {
      Value(uri) => println("      Declared outlet branch " + uri)
      Missing | Null => ()
    }
    try outlet.measurements() catch {
      error => println("      Outlet measurements " + inventory_error(error))
    } noraise {
      values =>
        if !(values.voltage_volts is Missing &&
          values.current_amps is Missing &&
          values.frequency_hz is Missing &&
          values.power_watts is Missing &&
          values.power_load_percent is Missing &&
          values.energy_kwh is Missing) {
          println(
            "      outlet_measured_V=\{reported_reading(values.voltage_volts)} measured_A=\{reported_reading(values.current_amps)} measured_Hz=\{reported_reading(values.frequency_hz)} measured_W=\{reported_reading(values.power_watts)} load_percent=\{reported_reading(values.power_load_percent)} energy_kWh=\{reported_reading(values.energy_kwh)}",
          )
        }
    }
  }
}

///|
fn print_power_outlet_groups(
  inventory : @moonredfish.TypedCollection[@moonredfish.OutletGroup],
) -> Unit {
  for group in readable(inventory) {
    println(
      "    Outlet group \{group.resource.uri} type=\{reported(group.group_type)} health=\{reported_health(group.status)}",
    )
    for uri in group.outlet_links.value().unwrap_or([]) {
      println("      Declared member outlet " + uri)
    }
    for uri in group.group_links.value().unwrap_or([]) {
      println("      Declared member outlet group " + uri)
    }
  }
}

///|
async fn print_distribution_inventory(
  client : @moonredfish.Client,
  category : String,
  inventory : @moonredfish.TypedCollection[@moonredfish.PowerDistribution],
) -> Unit {
  for item in readable(inventory) {
    println(
      "  Power distribution \{item.resource.uri} collection=\{category} type=\{reported(item.equipment_type)} health=\{reported_health(item.status)}",
    )
    println(
      "    rated_capacity_VA=\{reported(item.power_capacity_va)} model=\{reported(item.model)} firmware=\{reported(item.firmware_version)}",
    )
    try item.mains_redundancy() catch {
      error => println("    Mains redundancy " + inventory_error(error))
    } noraise {
      Value(group) => print_declared_redundancy_group("Mains", group)
      Missing | Null => ()
    }
    print_declared_redundancy("Power distribution", () => {
      item.distribution_redundancy()
    })
    try {
      if item.metrics(client) is Value(metrics) {
        println("    Power distribution metrics \{metrics.resource.uri}")
        println(
          "      measured_W=\{reported_reading(metrics.power_watts)} apparent_VA=\{reported(metrics.apparent_power_va())} load_percent=\{reported_reading(metrics.power_load_percent)} energy_kWh=\{reported_reading(metrics.energy_kwh)} lifetime_kWh=\{reported(metrics.lifetime_energy_kwh())} temperature_C=\{reported_reading(metrics.temperature_celsius)}",
        )
      }
    } catch {
      error =>
        println("    Power distribution metrics " + inventory_error(error))
    }
    print_power_circuits("Mains", item.mains(client))
    print_power_circuits("Branches", item.branches(client))
    print_power_circuits("Feeders", item.feeders(client))
    print_power_circuits("Subfeeds", item.subfeeds(client))
    print_power_outlets(item.outlets(client))
    print_power_outlet_groups(item.outlet_groups(client))
  }
}

///|
fn print_pool_capacity_bucket(
  indent : String,
  label : String,
  value : @moonredfish.Field[@moonredfish.StorageCapacityInfo],
) -> Unit {
  match value {
    Value(capacity) =>
      println(
        "\{indent}\{label} allocated_bytes=\{reported(capacity.allocated_bytes)} consumed_bytes=\{reported(capacity.consumed_bytes)} guaranteed_bytes=\{reported(capacity.guaranteed_bytes)} provisioned_bytes=\{reported(capacity.provisioned_bytes)}",
      )
    Missing => println(indent + label + " not reported")
    Null => println(indent + label + " null")
  }
}

///|
fn print_spare_resource_set_summary(
  indentation : String,
  label : String,
  spares : @moonredfish.SpareResourceSet,
) -> Unit {
  println(
    indentation +
    label +
    " \{spares.resource.uri} online=\{reported(spares.online)} type=\{reported(spares.resource_type)} provision=\{reported(spares.time_to_provision)} replenish=\{reported(spares.time_to_replenish)}",
  )
}

///|
fn print_capacity_sources(
  indent : String,
  label : String,
  read_count : () -> @moonredfish.Field[Int64] raise @moonredfish.RedfishError,
  read_rows : () -> @moonredfish.Field[
    Array[@moonredfish.StorageCapacitySource],
  ] raise @moonredfish.RedfishError,
) -> Unit {
  try read_count() catch {
    error =>
      println(
        indent + label + " capacity source count " + inventory_error(error),
      )
  } noraise {
    Missing => ()
    count =>
      println(indent + "capacity_sources_reported_count=\{reported(count)}")
  }
  try read_rows() catch {
    error =>
      println(indent + label + " capacity sources " + inventory_error(error))
  } noraise {
    Value(sources) => {
      println(indent + "capacity_sources_inline=\{sources.length()}")
      for index, source in sources {
        let state = match source.provided_capacity {
          Missing => "not reported"
          Null => "null"
          Value(_) => "reported"
        }
        println(
          indent + "  Capacity source[\{index}] provided_capacity=\{state}",
        )
        if source.provided_capacity is Value(capacity) {
          print_pool_capacity_bucket(indent + "    ", "data", capacity.data)
          print_pool_capacity_bucket(
            indent + "    ",
            "metadata",
            capacity.metadata,
          )
          print_pool_capacity_bucket(
            indent + "    ",
            "snapshot",
            capacity.snapshot,
          )
        }
      }
    }
    Null => println(indent + "capacity_sources_inline=null")
    Missing => ()
  }
}

///|
fn print_controller_nvme_ana(
  controller : @moonredfish.StorageController,
) -> Unit {
  let label = "Controller " + controller.resource.uri
  try controller.nvme_ana_observations() catch {
    error => println(label + " NVMe ANA observations " + inventory_error(error))
  } noraise {
    Value(rows) => {
      println(label + " nvme_ana_reported=\{rows.length()}")
      for index, row in rows {
        match row {
          Value(entry) =>
            println(
              "  ana[\{index}] state=\{reported(entry.access_state)} declared_volume=\{reported(entry.volume_uri)}",
            )
          Null => println("  ana[\{index}]=null")
          Missing => ()
        }
      }
    }
    Null => println(label + " nvme_ana_reported=null")
    Missing => ()
  }
}

///|
fn print_controller_nvme_placement(
  controller : @moonredfish.StorageController,
) -> Unit {
  let label = "Controller " + controller.resource.uri
  try controller.nvme_max_attached_namespaces() catch {
    error => println(label + " NVMe namespace limit " + inventory_error(error))
  } noraise {
    Missing => ()
    max_count =>
      println(label + " max_attached_namespaces=\{reported(max_count)}")
  }
  try controller.nvme_placement_capabilities() catch {
    error =>
      println(label + " NVMe placement capabilities " + inventory_error(error))
  } noraise {
    Value(info) =>
      println(
        label +
        " reports_namespace_granularity=\{reported(info.reports_namespace_granularity)} supports_nvm_sets=\{reported(info.supports_nvm_sets)} supports_endurance_groups=\{reported(info.supports_endurance_groups)}",
      )
    Null => println(label + " nvme_placement_capabilities=null")
    Missing => ()
  }
}

///|
fn print_controller_nvme_queues(
  controller : @moonredfish.StorageController,
) -> Unit {
  let label = "Controller " + controller.resource.uri
  try controller.nvme_queue_info() catch {
    error =>
      println(label + " NVMe queue observations " + inventory_error(error))
  } noraise {
    Value(info) =>
      println(
        label +
        " nvme_type=\{reported(info.controller_type)} nvme_version=\{reported(info.nvme_version)} submission_queues=\{reported(info.allocated_submission_queues)} completion_queues=\{reported(info.allocated_completion_queues)} max_queue_size_index=\{reported(info.max_queue_size)}",
      )
    Null => println(label + " nvme_queue_info=null")
    Missing => ()
  }
}

///|
fn print_controller_rates(controller : @moonredfish.StorageController) -> Unit {
  let label = "Controller " + controller.resource.uri
  try controller.controller_rates() catch {
    error => println(label + " reported rates " + inventory_error(error))
  } noraise {
    Value(rates) =>
      println(
        label +
        " consistency_check_rate_percent=\{reported(rates.consistency_check_rate_percent)} rebuild_rate_percent=\{reported(rates.rebuild_rate_percent)} transformation_rate_percent=\{reported(rates.transformation_rate_percent)}",
      )
    Null => println(label + " controller_rates=null")
    Missing => ()
  }
}

///|
fn print_controller_cache_summary(
  controller : @moonredfish.StorageController,
) -> Unit {
  let label = "Controller " + controller.resource.uri
  try controller.cache_summary() catch {
    error => println(label + " cache summary " + inventory_error(error))
  } noraise {
    Value(cache) =>
      println(
        label +
        " cache_total_MiB=\{reported(cache.total_size_mib)} cache_persistent_MiB=\{reported(cache.persistent_size_mib)} cache_health=\{reported_health(cache.status)}",
      )
    Null => println(label + " cache_summary=null")
    Missing => ()
  }
}

///|
fn print_controller_capabilities(
  controller : @moonredfish.StorageController,
) -> Unit {
  let label = "Controller " + controller.resource.uri
  let encode = fn(value : @moonredfish.Field[Array[String]]) -> String {
    match value {
      Missing => "not reported"
      Null => "null"
      Value(items) => Json::array(items.map(Json::string)).stringify()
    }
  }
  try {
    let control = controller.supported_controller_protocols()
    let devices = controller.supported_device_protocols()
    let raid = controller.supported_raid_types()
    if !(control is Missing && devices is Missing && raid is Missing) {
      println(
        label +
        " controller_protocols=\{encode(control)} device_protocols=\{encode(devices)} raid_types=\{reported_nullable_names(raid)}",
      )
    }
  } catch {
    error => println(label + " capabilities " + inventory_error(error))
  }
}

///|
fn print_drive_operation_observations(drive : @moonredfish.Drive) -> Unit {
  let label = "Drive " + drive.resource.uri
  try drive.operation_observations() catch {
    error =>
      println(label + " operation observations " + inventory_error(error))
  } noraise {
    Value(entries) => {
      println(label + " operations_reported=\{entries.length()}")
      for index, entry in entries {
        println(
          "  operation[\{index}] type=\{reported(entry.operation_type)} legacy_name=\{reported(entry.legacy_name)} percent_complete=\{reported(entry.percentage_complete)}",
        )
      }
    }
    Null => println(label + " operations_reported=null")
    Missing => ()
  }
}

///|
fn print_drive_spare_observations(drive : @moonredfish.Drive) -> Unit {
  let label = "Drive " + drive.resource.uri
  try {
    let spare_type = drive.hot_spare_type()
    let indicator = drive.status_indicator()
    if !(spare_type is Missing && indicator is Missing) {
      println(
        label +
        " hot_spare_type=\{reported(spare_type)} status_indicator=\{reported(indicator)}",
      )
    }
  } catch {
    error => println(label + " spare metadata " + inventory_error(error))
  }
}

///|
fn print_drive_encryption(drive : @moonredfish.Drive, indent : String) -> Unit {
  let label = indent + "Drive " + drive.resource.uri
  try {
    let ability = drive.encryption_ability()
    let status = drive.encryption_status()
    if !(ability is Missing && status is Missing) {
      println(
        label +
        " encryption_ability=\{reported(ability)} encryption_status=\{reported(status)}",
      )
    }
  } catch {
    error => println(label + " encryption metadata " + inventory_error(error))
  }
}

///|
fn print_volume_ana_group_id(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.ana_group_id() catch {
    error => println(indent + "Volume ANA group " + inventory_error(error))
  } noraise {
    Missing => ()
    group => println(indent + "ana_group_id=\{reported(group)}")
  }
}

///|
fn print_volume_encryption(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try {
    let encrypted = volume.encrypted()
    let types = volume.encryption_types()
    if !(encrypted is Missing && types is Missing) {
      let names = match types {
        Missing => "not reported"
        Null => "null"
        Value(values) => Json::array(values.map(Json::string)).stringify()
      }
      println(
        indent + "encrypted=\{reported(encrypted)} encryption_types=\{names}",
      )
    }
  } catch {
    error =>
      println(indent + "Volume encryption metadata " + inventory_error(error))
  }
}

///|
fn print_volume_nvme_format_report(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.nvme_lba_format_report() catch {
    error =>
      println(indent + "Volume NVMe format report " + inventory_error(error))
  } noraise {
    Value(info) =>
      if !(info.formatted_size_code is Missing &&
        info.number_lba_formats is Missing &&
        info.supported_formats is Missing) {
        println(
          indent +
          "formatted_lba_size_code=\{reported(info.formatted_size_code)} number_lba_formats=\{reported(info.number_lba_formats)} supported_lba_formats=\{reported_nullable_names(info.supported_formats)}",
        )
      }
    Missing | Null => ()
  }
}

///|
fn print_drive_role_row(label : String, drive : @moonredfish.Drive) -> Unit {
  println(
    label +
    "\{drive.resource.uri} block_bytes=\{reported(drive.block_size_bytes())} capacity_bytes=\{reported(drive.capacity_bytes)}",
  ) catch {
    error => println(label + drive.resource.uri + " " + inventory_error(error))
  }
}

///|
async fn print_root_volume_drive_role(
  row_label : String,
  error_label : String,
  read : async () -> @moonredfish.TypedCollection[@moonredfish.Drive],
) -> Unit {
  try read() catch {
    error => println(error_label + inventory_error(error))
  } noraise {
    inventory =>
      for drive in readable(inventory, error_prefix=error_label) {
        print_drive_role_row(row_label, drive)
      }
  }
}

///|
fn print_volume_nvme_features(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.nvme_namespace_features() catch {
    error =>
      println(
        indent + "Volume NVMe namespace features " + inventory_error(error),
      )
  } noraise {
    Value(info) =>
      println(
        indent +
        "namespace_supports_atomic_transaction_size=\{reported(info.supports_atomic_transaction_size)} deallocated_or_unwritten_lb_error=\{reported(info.supports_deallocated_or_unwritten_lb_error)} io_performance_hints=\{reported(info.supports_io_performance_hints)} nguid_reuse=\{reported(info.supports_nguid_reuse)} thin_provisioning=\{reported(info.supports_thin_provisioning)}",
      )
    Null => println(indent + "nvme_namespace_features=null")
    Missing => ()
  }
}

///|
fn print_volume_nvme_namespace(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.nvme_namespace_info() catch {
    error => println(indent + "Volume NVMe namespace " + inventory_error(error))
  } noraise {
    Value(info) =>
      println(
        indent +
        "namespace_id=\{reported(info.namespace_id)} namespace_type=\{reported(info.namespace_type)} legacy_namespace_type=\{reported(info.legacy_type)} nvme_version=\{reported(info.nvme_version)} shareable=\{reported(info.is_shareable)}",
      )
    Null => println(indent + "nvme_namespace=null")
    Missing => ()
  }
  try volume.nvme_active_lba_format() catch {
    error =>
      println(indent + "Volume active LBA format " + inventory_error(error))
  } noraise {
    Value(format) =>
      println(
        indent +
        "active_lba_data_bytes=\{reported(format.data_size_bytes)} active_lba_metadata_bytes=\{reported(format.metadata_size_bytes)}",
      )
    Null => println(indent + "active_lba_format=null")
    Missing => ()
  }
}

///|
fn print_low_space_thresholds(
  indent : String,
  read : () -> @moonredfish.Field[Array[@moonredfish.Field[Int64]]] raise @moonredfish.RedfishError,
) -> Unit {
  try read() catch {
    error => println(indent + "Low-space thresholds " + inventory_error(error))
  } noraise {
    Value(entries) => {
      let tokens = entries.map(entry => reported(entry))
      println(
        indent + "low_space_warning_thresholds_percent=[\{tokens.join(",")}]",
      )
    }
    Null => println(indent + "low_space_warning_thresholds_percent=null")
    Missing => ()
  }
}

///|
fn print_volume_capacity_breakdown(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.capacity_breakdown() catch {
    error =>
      println(indent + "Volume capacity breakdown " + inventory_error(error))
  } noraise {
    Value(capacity) => {
      println(
        indent +
        "volume_capacity thin_provisioned=\{reported(capacity.is_thin_provisioned)}",
      )
      print_pool_capacity_bucket(indent + "  ", "data", capacity.data)
      print_pool_capacity_bucket(indent + "  ", "metadata", capacity.metadata)
      print_pool_capacity_bucket(indent + "  ", "snapshot", capacity.snapshot)
    }
    Null => println(indent + "volume_capacity=null")
    Missing => ()
  }
  try volume.remaining_capacity_percent() catch {
    error =>
      println(indent + "Volume remaining capacity " + inventory_error(error))
  } noraise {
    Missing => ()
    value => println(indent + "remaining_capacity_percent=\{reported(value)}")
  }
}

///|
fn print_volume_geometry(volume : @moonredfish.Volume, indent : String) -> Unit {
  try {
    let block = volume.block_size_bytes()
    let maximum = volume.max_block_size_bytes()
    let strip = volume.strip_size_bytes()
    if !(block is Missing && maximum is Missing && strip is Missing) {
      println(
        indent +
        "block_bytes=\{reported(block)} max_block_bytes=\{reported(maximum)} strip_bytes=\{reported(strip)} optimum_io_bytes=\{reported(volume.optimum_io_size_bytes)}",
      )
    }
  } catch {
    error => println(indent + "Volume geometry " + inventory_error(error))
  }
}

///|
fn print_volume_operation_observations(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.operation_observations() catch {
    error =>
      println(
        indent + "Volume operation observations " + inventory_error(error),
      )
  } noraise {
    Value(entries) => {
      println(indent + "volume_operations_reported=\{entries.length()}")
      for index, entry in entries {
        println(
          indent +
          "  operation[\{index}] type=\{reported(entry.operation_type)} legacy_name=\{reported(entry.legacy_name)} percent_complete=\{reported(entry.percentage_complete)}",
        )
      }
    }
    Null => println(indent + "volume_operations_reported=null")
    Missing => ()
  }
}

///|
fn print_volume_cache_observations(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try {
    let read_policy = volume.read_cache_policy()
    let write_policy = volume.write_cache_policy()
    let write_state = volume.write_cache_state()
    let write_hole = volume.write_hole_protection_policy()
    if !(read_policy is Missing &&
      write_policy is Missing &&
      write_state is Missing &&
      write_hole is Missing) {
      println(
        indent +
        "read_cache_policy=\{reported(read_policy)} write_cache_policy=\{reported(write_policy)} write_cache_state=\{reported(write_state)} write_hole_protection_policy=\{reported(write_hole)}",
      )
    }
  } catch {
    error => println(indent + "Volume cache metadata " + inventory_error(error))
  }
}

///|
fn print_volume_providing_pool(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.providing_storage_pool_uri() catch {
    error => println(indent + "Volume providing pool " + inventory_error(error))
  } noraise {
    Value(uri) => println(indent + "Declared providing pool " + uri)
    Missing | Null => ()
  }
}

///|
async fn print_volume_class_of_service(
  client : @moonredfish.Client,
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try volume.class_of_service(client) catch {
    error =>
      println(indent + "Volume class of service " + inventory_error(error))
  } noraise {
    Value(policy) =>
      println(
        indent +
        "Volume class of service \{policy.resource.uri} version=\{reported(policy.version)}",
      )
    Missing | Null => ()
  }
}

///|
fn print_volume_replication(
  volume : @moonredfish.Volume,
  indent : String,
) -> Unit {
  try {
    let state = volume.replication_enabled()
    let count = volume.replica_targets_count()
    if !(state is Missing && count is Missing) {
      println(
        indent +
        "replication_enabled=\{reported(state)} replica_targets_reported_count=\{reported(count)}",
      )
    }
  } catch {
    error => println(indent + "Volume replication " + inventory_error(error))
  }
  try volume.replica_target_uris() catch {
    error =>
      println(indent + "Volume replica declarations " + inventory_error(error))
  } noraise {
    Value(uris) =>
      for uri in uris {
        println(
          indent + "Declared replica target \{Json::string(uri).stringify()}",
        )
      }
    Missing | Null => ()
  }
  try volume.remote_replica_target_uris() catch {
    error =>
      println(
        indent + "Volume remote replica declarations " + inventory_error(error),
      )
  } noraise {
    Missing => ()
    remote =>
      println(
        indent + "remote_replica_targets=\{reported_nullable_names(remote)}",
      )
  }
}

///|
fn print_pool_remaining_capacity(
  pool : @moonredfish.StoragePool,
  indentation : String,
) -> Unit {
  println(
    indentation +
    "remaining_capacity_percent=\{reported(pool.remaining_capacity_percent())}",
  ) catch {
    error =>
      println(indentation + "Pool remaining capacity " + inventory_error(error))
  }
}

///|
fn print_pool_replacement_observations(
  pool : @moonredfish.StoragePool,
  indent : String,
) -> Unit {
  try {
    let replication = pool.replication_enabled()
    let replacement_count = pool.recoverable_capacity_source_count()
    if !(replication is Missing && replacement_count is Missing) {
      println(
        indent +
        "replication_enabled=\{reported(replication)} recoverable_capacity_source_count=\{reported(replacement_count)}",
      )
    }
  } catch {
    error =>
      println(
        indent +
        "Pool replication or replacement count " +
        inventory_error(error),
      )
  }
}

///|
async fn print_pool_topology(
  client : @moonredfish.Client,
  pool : @moonredfish.StoragePool,
  indentation : String,
) -> Unit {
  try pool.owning_storage_resource_uri() catch {
    error =>
      println(indentation + "Pool owning storage " + inventory_error(error))
  } noraise {
    Value(path) => println(indentation + "Declared owning storage " + path)
    Missing | Null => ()
  }
  try pool.allocated_pools(client) catch {
    error => println(indentation + "Allocated pools " + inventory_error(error))
  } noraise {
    inventory =>
      for child in readable(inventory) {
        println(
          indentation +
          "Allocated pool \{child.resource.uri} health=\{reported_health(child.status)}",
        )
        if child.capacity is Value(capacity) {
          print_pool_capacity_bucket(indentation + "  ", "data", capacity.data)
        }
      }
  }
  try pool.spare_resource_sets(client) catch {
    error => println(indentation + "Pool spare sets " + inventory_error(error))
  } noraise {
    inventory =>
      for spares in readable(inventory) {
        print_spare_resource_set_summary(
          indentation, "Spare resource set", spares,
        )
      }
  }
  try pool.classes_of_service(client) catch {
    error =>
      println(indentation + "Pool service classes " + inventory_error(error))
  } noraise {
    inventory =>
      for summary in readable(inventory) {
        println(
          indentation +
          "Storage class of service \{summary.resource.uri} version=\{reported(summary.version)}",
        )
      }
  }
}

///|
async fn main {
  let usage = "usage: inventory_snapshot [--archive snapshot.json [--json] [--include-direct-drives] [--include-storage-hosts] [--include-storage-services] [--require-captured]]"
  match @env.args() {
    [_] => ()
    [_, "--archive", path, .. flags] => {
      let mut json = false
      let mut include_direct = false
      let mut include_storage_hosts = false
      let mut include_storage_services = false
      let mut require_captured = false
      for flag in flags {
        match flag {
          "--json" if !json => json = true
          "--include-direct-drives" if !include_direct => include_direct = true
          "--include-storage-hosts" if !include_storage_hosts =>
            include_storage_hosts = true
          "--include-storage-services" if !include_storage_services =>
            include_storage_services = true
          "--require-captured" if !require_captured => require_captured = true
          _ => fail(usage)
        }
      }
      let incomplete = print_saved_archive(
        path,
        json~,
        include_direct~,
        include_storage_hosts~,
        include_storage_services~,
      )
      if require_captured && incomplete {
        @env.exit(2)
      }
      return
    }
    _ => fail(usage)
  }
  let client = @moonredfish.Client::from_inventory(inventory_snapshot())
  let root = client.service_root()
  try root.manager_providing_service_uri() catch {
    error => println("Service-providing manager " + inventory_error(error))
  } noraise {
    Value(path) => println("Service-providing manager " + path)
    Missing | Null => ()
  }
  for manager in readable(client.list_managers(root)) {
    println(
      "Manager \{manager.resource.uri} type=\{reported(manager.manager_type)} health=\{reported_health(manager.status)}",
    )
    try manager.managed_system_uris() catch {
      error => println("Manager managed systems " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("Manager \{manager.resource.uri} manages system \{path}")
        }
      Missing | Null => ()
    }
    try manager.managed_chassis_uris() catch {
      error => println("Manager managed chassis " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("Manager \{manager.resource.uri} manages chassis \{path}")
        }
      Missing | Null => ()
    }
    try manager.containing_chassis_uri() catch {
      error => println("Manager physical chassis " + inventory_error(error))
    } noraise {
      Value(path) =>
        println("Manager \{manager.resource.uri} located in chassis \{path}")
      Missing | Null => ()
    }
    print_declared_role_uris(
      "",
      "manager \{manager.resource.uri} managed peer",
      () => manager.managed_manager_uris(),
    )
    print_declared_role_uris(
      "",
      "manager \{manager.resource.uri} managing peer",
      () => manager.managing_manager_uris(),
    )
    try manager.active_software_image(client) catch {
      error =>
        println(
          "Manager \{manager.resource.uri} active firmware " +
          inventory_error(error),
        )
    } noraise {
      Value(image) =>
        println(
          "Manager \{manager.resource.uri} active firmware \{image.resource.uri} version=\{reported(image.version)} reported_manager_version=\{reported(manager.firmware_version)}",
        )
      Missing | Null => ()
    }
    print_declared_role_uris(
      "",
      "manager \{manager.resource.uri} applicable firmware",
      () => manager.software_image_uris(),
    )
    try manager.diagnostic_data(client) catch {
      error => println("Manager diagnostics " + inventory_error(error))
    } noraise {
      Value(data) => {
        println("Manager diagnostics " + data.resource.uri)
        println(
          "  service_root_uptime_s=\{reported(data.service_root_uptime_seconds)} free_storage_KiB=\{reported(data.free_storage_space_kib)}",
        )
        try data.boot_time_statistics() catch {
          error => println("  Manager boot times " + inventory_error(error))
        } noraise {
          Value(boot) =>
            println(
              "  boot_firmware_s=\{reported(boot.firmware_time_seconds)} boot_loader_s=\{reported(boot.loader_time_seconds)} boot_kernel_s=\{reported(boot.kernel_time_seconds)} boot_initrd_s=\{reported(boot.initrd_time_seconds)} boot_user_space_s=\{reported(boot.user_space_time_seconds)}",
            )
          Missing | Null => ()
        }
        try data.memory_statistics() catch {
          error => println("  Manager memory " + inventory_error(error))
        } noraise {
          Value(memory) =>
            println(
              "  manager_memory_total_bytes=\{reported(memory.total_bytes)} available_bytes=\{reported(memory.available_bytes)} free_bytes=\{reported(memory.free_bytes)} used_bytes=\{reported(memory.used_bytes)} buffers_cache_bytes=\{reported(memory.buffers_and_cache_bytes)} shared_bytes=\{reported(memory.shared_bytes)}",
            )
          Missing | Null => ()
        }
        try data.memory_ecc_statistics() catch {
          error => println("  Manager memory ECC " + inventory_error(error))
        } noraise {
          Value(ecc) =>
            println(
              "  manager_memory_correctable_ECC=\{reported(ecc.correctable_ecc_error_count)} uncorrectable_ECC=\{reported(ecc.uncorrectable_ecc_error_count)}",
            )
          Missing | Null => ()
        }
        try data.processor_statistics() catch {
          error => println("  Manager processor " + inventory_error(error))
        } noraise {
          Value(cpu) =>
            println(
              "  manager_cpu_kernel_percent=\{reported(cpu.kernel_percent)} user_percent=\{reported(cpu.user_percent)}",
            )
          Missing | Null => ()
        }
        try data.i2c_buses() catch {
          error => println("  Manager bus statistics " + inventory_error(error))
        } noraise {
          Value(buses) =>
            for index, bus in buses {
              println(
                "  manager_i2c_entry=\{index} name=\{reported(bus.name)} transactions=\{reported(bus.total_transaction_count)} bus_errors=\{reported(bus.bus_error_count)} nacks=\{reported(bus.nack_count)}",
              )
            }
          Missing | Null => ()
        }
      }
      Missing | Null => ()
    }
  }
  for facility in readable(client.list_facilities(root)) {
    println(
      "Facility \{facility.resource.uri} type=\{reported(facility.facility_type)} " +
      reported_health_summary(facility.status),
    )
    try facility.parent_facility_uri() catch {
      error => println("  Parent facility " + inventory_error(error))
    } noraise {
      Value(path) => println("  Declared parent facility " + path)
      Missing | Null => ()
    }
    try facility.child_facility_uris() catch {
      error => println("  Child facilities " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared child facility " + path)
        }
      Missing | Null => ()
    }
    try facility.managing_manager_uris() catch {
      error => println("  Facility managing peers " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared facility manager " + path)
        }
      Missing | Null => ()
    }
    try facility.contained_chassis_uris() catch {
      error =>
        println("  Facility chassis declarations " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared directly contained chassis " + path)
        }
      Missing | Null => ()
    }
    print_declared_role_uris("  ", "facility CDU", () => facility.cdu_uris())
    print_declared_role_uris("  ", "facility cooling loop", () => {
      facility.cooling_loop_uris()
    })
    print_declared_role_uris("  ", "facility immersion unit", () => {
      facility.immersion_unit_uris()
    })
    print_declared_role_uris("  ", "facility rack PDU", () => {
      facility.rack_pdu_uris()
    })
    print_declared_role_uris("  ", "facility floor PDU", () => {
      facility.floor_pdu_uris()
    })
    print_declared_role_uris("  ", "facility electrical bus", () => {
      facility.electrical_bus_uris()
    })
    print_declared_role_uris("  ", "facility power shelf", () => {
      facility.power_shelf_uris()
    })
    print_declared_role_uris("  ", "facility switchgear", () => {
      facility.switchgear_uris()
    })
    print_declared_role_uris("  ", "facility transfer switch", () => {
      facility.transfer_switch_uris()
    })
    print_facility_environment("Facility environment", async fn() {
      facility.environment_metrics(client)
    })
    print_facility_environment("Outdoor environment", async fn() {
      facility.ambient_metrics(client)
    })
    for domain in readable(facility.power_domains(client)) {
      println(
        "  Power domain \{domain.resource.uri} " +
        reported_health_summary(domain.status),
      )
      print_domain_declarations("power domain manager", () => {
        domain.managing_manager_uris()
      })
      print_domain_declarations("rack PDU", () => domain.rack_pdu_uris())
      print_domain_declarations("floor PDU", () => domain.floor_pdu_uris())
      print_domain_declarations("electrical bus", () => {
        domain.electrical_bus_uris()
      })
      print_domain_declarations("power shelf", () => domain.power_shelf_uris())
      print_domain_declarations("switchgear", () => domain.switchgear_uris())
      print_domain_declarations("transfer switch", () => {
        domain.transfer_switch_uris()
      })
    }
  }
  for registry in readable(client.list_message_registry_files(root)) {
    let languages = match registry.languages {
      Value(names) =>
        "[" + names.map(name => Json::string(name).stringify()).join(",") + "]"
      Missing => "not reported"
      Null => "null"
    }
    println(
      "Registry locator \{registry.resource.uri} registry=\{reported(registry.registry)} languages=\{languages}",
    )
    for location in registry.locations.value().unwrap_or([]) {
      println(
        "  language=\{reported(location.language)} colocated_uri=\{reported(location.uri)} publication_uri=\{reported(location.publication_uri)} archive_uri=\{reported(location.archive_uri)} archive_file=\{reported(location.archive_file)}",
      )
    }
  }
  try client.job_service(root) catch {
    error => println("Job service " + inventory_error(error))
  } noraise {
    Value(service) => {
      println(
        "Job service \{service.resource.uri} enabled=\{reported(service.service_enabled)} time=\{reported(service.date_time)} validation_policy=\{reported(service.validation_policy)} health=\{reported_health(service.status)}",
      )
      println("  declared_jobs=\{reported(service.jobs_uri)}")
      for job in readable(service.jobs(client)) {
        println(
          "  Job \{job.resource.uri} id=\{job.resource.id.unwrap_or("not reported")} state=\{reported(job.job_state)} status=\{reported(job.job_status)} percent_complete=\{reported(job.percent_complete)}",
        )
        println(
          "    started=\{reported(job.start_time)} ended=\{reported(job.end_time)}",
        )
      }
    }
    Missing | Null => ()
  }
  try client.event_service(root) catch {
    error => println("Event service " + inventory_error(error))
  } noraise {
    Value(service) => {
      println(
        "Event service \{service.resource.uri} enabled=\{reported(service.service_enabled)} retry_attempts=\{reported(service.delivery_retry_attempts)} retry_interval_s=\{reported(service.delivery_retry_interval_seconds)} health=\{reported_health(service.status)}",
      )
      println(
        "  formats=\{reported_nullable_names(service.event_format_types)} registries=\{reported_nullable_names(service.registry_prefixes)} resource_types=\{reported_nullable_names(service.resource_types)}",
      )
      println(
        "  declared_event_stream=\{reported(service.server_sent_event_uri)}",
      )
    }
    Missing | Null => ()
  }
  try client.telemetry_service(root) catch {
    error => println("Telemetry service " + inventory_error(error))
  } noraise {
    Value(service) => {
      println(
        "Telemetry service \{service.resource.uri} enabled=\{reported(service.service_enabled)} min_collection_interval=\{reported(service.min_collection_interval)} max_reports=\{reported(service.max_reports)} health=\{reported_health(service.status)}",
      )
      println(
        "  declared_metric_reports=\{reported(service.metric_reports_uri)} declared_metric_report_definitions=\{reported(service.metric_report_definitions_uri)}",
      )
      for entry in readable(service.metric_report_entries(client)) {
        guard entry.inline_report is Value(report) else {
          println(
            "  Declared metric report \{entry.uri} inline report not supplied",
          )
          continue
        }
        println(
          "  Inline metric report \{entry.uri} report_timestamp=\{reported(report.timestamp)} declared_definition=\{reported(report.metric_report_definition_uri)}",
        )
        for metric in report.metric_values.value().unwrap_or([]) {
          println(
            "    metric=\{reported(metric.metric_id)} value=\{reported_metric_text(metric.value)} sample_timestamp=\{reported(metric.timestamp)} property=\{reported(metric.metric_property)}",
          )
          try metric.metric_definition_link() catch {
            error =>
              println(
                "      Declared legacy metric definition " +
                inventory_error(error),
              )
          } noraise {
            Value(uri) =>
              println("      Declared legacy metric definition " + uri)
            Missing | Null => ()
          }
        }
      }
      for definition in readable(service.metric_report_definitions(client)) {
        println(
          "  Metric report definition \{definition.resource.uri} mode=\{reported(definition.definition_type)} enabled=\{reported(definition.enabled)} health=\{reported_health(definition.status)}",
        )
        let (interval, occurrences) = match definition.schedule {
          Value(schedule) =>
            (
              reported(schedule.recurrence_interval),
              reported(schedule.max_occurrences),
            )
          Missing => ("not reported", "not reported")
          Null => ("null", "null")
        }
        println(
          "    recurrence_interval=\{interval} max_occurrences=\{occurrences} report_updates=\{reported(definition.report_updates)} timespan=\{reported(definition.report_timespan)} declared_report=\{reported(definition.metric_report_uri)}",
        )
      }
      for definition in readable(service.metric_definitions(client)) {
        println(
          "  Metric definition \{definition.resource.uri} type=\{reported(definition.metric_type)} data_type=\{reported(definition.metric_data_type)} units=\{reported(definition.units)} implementation=\{reported(definition.implementation)}",
        )
        println(
          "    linear=\{reported(definition.is_linear)} precision=\{reported(definition.precision)} physical_context=\{reported(definition.physical_context)} sensing_interval=\{reported(definition.sensing_interval)}",
        )
      }
    }
    Missing | Null => ()
  }
  try client.power_equipment(root) catch {
    error => println("Power equipment " + inventory_error(error))
  } noraise {
    Value(equipment) => {
      let rollup = match equipment.status {
        Value(health) => reported(health.health_rollup)
        Missing => "not reported"
        Null => "null"
      }
      println(
        "Power equipment \{equipment.resource.uri} health=\{reported_health(equipment.status)} health_rollup=\{rollup}",
      )
      println(
        "  declared_rack_pdus=\{reported(equipment.rack_pdus_uri)} declared_floor_pdus=\{reported(equipment.floor_pdus_uri)} declared_power_shelves=\{reported(equipment.power_shelves_uri)}",
      )
      println(
        "  declared_electrical_buses=\{reported(equipment.electrical_buses_uri)} declared_switchgear=\{reported(equipment.switchgear_uri)} declared_transfer_switches=\{reported(equipment.transfer_switches_uri)}",
      )
      print_distribution_inventory(
        client,
        "RackPDUs",
        equipment.rack_pdus(client),
      )
      print_distribution_inventory(
        client,
        "FloorPDUs",
        equipment.floor_pdus(client),
      )
      print_distribution_inventory(
        client,
        "PowerShelves",
        equipment.power_shelves(client),
      )
      print_distribution_inventory(
        client,
        "ElectricalBuses",
        equipment.electrical_buses(client),
      )
      print_distribution_inventory(
        client,
        "Switchgear",
        equipment.switchgear(client),
      )
      print_distribution_inventory(
        client,
        "TransferSwitches",
        equipment.transfer_switches(client),
      )
    }
    Missing | Null => ()
  }
  let cooling_snapshot : CoolingTopologySnapshot = {
    by_uri: Map([]),
    failures: Map([]),
  }
  try client.thermal_equipment(root) catch {
    error => println("Thermal equipment " + inventory_error(error))
  } noraise {
    Value(equipment) => {
      println(
        "Thermal equipment \{equipment.resource.uri} health=\{reported_health(equipment.status)}",
      )
      for group in equipment.cooling_loop_redundancy.value().unwrap_or([]) {
        println(
          "  Cooling loop group \{reported(group.group_name)} health=\{reported_health(group.status)}",
        )
        for uri in group.member_links.value().unwrap_or([]) {
          println("    declared cooling loop " + uri)
        }
      }
      for cooling in readable(equipment.cooling_loops(client)) {
        println(
          "  Cooling loop \{cooling.resource.uri} type=\{reported(cooling.loop_type)} health=\{reported_health(cooling.status)}",
        )
        println(
          "    level_percent=\{reported_reading(cooling.coolant_level_percent)} level_status=\{reported(cooling.coolant_level_status)} quality=\{reported(cooling.coolant_quality)} rated_flow_L_per_min=\{reported(cooling.rated_flow_liters_per_minute)} rated_pressure_kPa=\{reported(cooling.rated_pressure_kpa)}",
        )
        println(
          "    supply_equipment=\{reported_nullable_names(cooling.supply_equipment_name_entries())} consuming_equipment=\{reported_nullable_names(cooling.consuming_equipment_name_entries())}",
        )
        try cooling.containing_chassis_uri() catch {
          error =>
            println("    Loop physical chassis " + inventory_error(error))
        } noraise {
          Value(path) => println("    Declared loop enclosure chassis " + path)
          Missing | Null => ()
        }
        try cooling.containing_facility_uri() catch {
          error =>
            println("    Loop physical facility " + inventory_error(error))
        } noraise {
          Value(path) => println("    Declared loop enclosure facility " + path)
          Missing | Null => ()
        }
        print_declared_role_uris("    ", "cooling loop manager", () => {
          cooling.managing_manager_uris()
        })
        print_connectors("primary", cooling.primary_coolant_connectors(client))
        print_connectors(
          "secondary",
          cooling.secondary_coolant_connectors(client),
        )
      }
      print_cooling_units(
        client,
        "CDUs",
        equipment.cdus(client),
        cooling_snapshot,
      )
      print_cooling_units(
        client,
        "HeatExchangers",
        equipment.heat_exchangers(client),
        cooling_snapshot,
      )
      print_cooling_units(
        client,
        "ImmersionUnits",
        equipment.immersion_units(client),
        cooling_snapshot,
      )
      print_cooling_units(
        client,
        "RPUs",
        equipment.rpus(client),
        cooling_snapshot,
      )
    }
    Missing | Null => ()
  }
  for storage_system in readable(client.list_storage_systems(root)) {
    let roles = try storage_system.hosting_roles() catch {
      error => inventory_error(error)
    } noraise {
      Value(entries) =>
        "[" +
        entries.map(entry => Json::string(entry).stringify()).join(",") +
        "]"
      Missing => "not reported"
      Null => "null"
    }
    println(
      "Storage system \{storage_system.resource.uri} roles=\{roles} health=\{reported_health(storage_system.status)}",
    )
  }
  for
    storage in readable(
      client.list_root_storage(root),
      error_prefix="Root storage: ",
    ) {
    println(
      "Root storage subsystem \{storage.resource.uri} \{reported_health_summary(storage.status)}",
    )
    try storage.volumes(client) catch {
      error => println("  Root storage volumes " + inventory_error(error))
    } noraise {
      inventory =>
        for
          volume in readable(inventory, error_prefix="  Root storage volumes: ") {
          println(
            "  Root storage volume \{volume.resource.uri} raid=\{reported(volume.raid_type)} capacity_bytes=\{reported(volume.capacity_bytes)}",
          )
          print_root_volume_drive_role(
            "    Root volume member ",
            "    Root volume member drives: ",
            async fn() { volume.drives(client) },
          )
          print_root_volume_drive_role(
            "    Root volume spare ",
            "    Root volume dedicated spare drives: ",
            async fn() { volume.dedicated_spare_drives(client) },
          )
        }
    }
  }
  for storage_service in readable(client.list_storage_services(root)) {
    let rollup = match storage_service.status {
      Value(health) => reported(health.health_rollup)
      Missing => "not reported"
      Null => "null"
    }
    println(
      "Storage service \{storage_service.resource.uri} health=\{reported_health(storage_service.status)} health_rollup=\{rollup}",
    )
    println(
      "  declared_drives=\{reported(storage_service.drives_uri)} declared_storage_pools=\{reported(storage_service.storage_pools_uri)} declared_volumes=\{reported(storage_service.volumes_uri)}",
    )
    try storage_service.default_class_of_service(client) catch {
      error => println("  Service default class " + inventory_error(error))
    } noraise {
      Value(summary) =>
        println(
          "  Service default class \{summary.resource.uri} version=\{reported(summary.version)}",
        )
      Missing | Null => ()
    }
    try storage_service.classes_of_service(client) catch {
      error => println("  Service classes " + inventory_error(error))
    } noraise {
      inventory =>
        for summary in readable(inventory) {
          println(
            "  Service class \{summary.resource.uri} version=\{reported(summary.version)}",
          )
        }
    }
    try storage_service.spare_resource_sets(client) catch {
      error => println("  Service spare sets " + inventory_error(error))
    } noraise {
      inventory =>
        for spares in readable(inventory) {
          print_spare_resource_set_summary(
            "  ", "Service spare resource set", spares,
          )
        }
    }
    try storage_service.file_systems(client) catch {
      error => println("  Service file systems " + inventory_error(error))
    } noraise {
      inventory =>
        for fs in readable(inventory) {
          println(
            "  Service file system \{fs.resource.uri} block_bytes=\{reported(fs.block_size_bytes)}",
          )
          println(
            "    cluster_bytes=\{reported(fs.cluster_size_bytes())} max_filename_bytes=\{reported(fs.max_file_name_length_bytes())} case_preserved=\{reported(fs.case_preserved())} case_sensitive=\{reported(fs.case_sensitive())}",
          ) catch {
            error =>
              println("    File system geometry " + inventory_error(error))
          }
          println(
            "    access_capabilities=\{reported_nullable_names(fs.access_capabilities())} character_code_sets=\{reported_nullable_names(fs.character_code_sets())}",
          ) catch {
            error =>
              println("    File system capabilities " + inventory_error(error))
          }
          try fs.data_capacity() catch {
            error =>
              println("    File system capacity " + inventory_error(error))
          } noraise {
            capacity => print_pool_capacity_bucket("    ", "data", capacity)
          }
          try fs.remaining_data_capacity() catch {
            error =>
              println("    Remaining data capacity " + inventory_error(error))
          } noraise {
            capacity =>
              print_pool_capacity_bucket("    ", "remaining_data", capacity)
          }
          try fs.remaining_capacity_percent() catch {
            error =>
              println(
                "    Remaining capacity percent " + inventory_error(error),
              )
          } noraise {
            percent =>
              println("    remaining_capacity_percent=\{reported(percent)}")
          }
          print_low_space_thresholds("    ", () => {
            fs.low_space_warning_threshold_percents()
          })
          print_capacity_sources(
            "    ",
            "File system",
            () => fs.capacity_sources_count(),
            () => fs.capacity_sources(),
          )
          println(
            "    replication_enabled=\{reported(fs.replication_enabled())} replica_targets_reported_count=\{reported(fs.replica_targets_count())}",
          ) catch {
            error =>
              println("    File system replication " + inventory_error(error))
          }
          try fs.replica_target_uris() catch {
            error =>
              println(
                "    File system replica declarations " + inventory_error(error),
              )
          } noraise {
            Value(uris) =>
              for uri in uris {
                println(
                  "    Declared replica target \{Json::string(uri).stringify()}",
                )
              }
            Missing | Null => ()
          }
          try fs.class_of_service(client) catch {
            error =>
              println(
                "    File system class of service " + inventory_error(error),
              )
          } noraise {
            Value(policy) =>
              println(
                "    File system class of service \{policy.resource.uri} version=\{reported(policy.version)}",
              )
            Missing | Null => ()
          }
          try fs.metrics(client) catch {
            error =>
              println("    File system metrics " + inventory_error(error))
          } noraise {
            Value(data) => {
              println("    File system metrics " + data.resource.uri)
              println(
                "      compression_saved_bytes=\{reported(data.compression_savings_bytes)} dedup_saved_bytes=\{reported(data.deduplication_savings_bytes)} thin_provisioning_saved_bytes=\{reported(data.thin_provisioning_savings_bytes)}",
              )
              try data.io_statistics() catch {
                error =>
                  println(
                    "      File system IO statistics " + inventory_error(error),
                  )
              } noraise {
                Value(io) =>
                  println(
                    "      io_reads=\{reported(io.read_io_requests)} io_written_KiB=\{reported(io.write_io_kib)} write_time=\{reported(io.write_io_request_time)}",
                  )
                Missing | Null => ()
              }
            }
            Missing | Null => ()
          }
        }
    }
    try storage_service.metrics(client) catch {
      error => println("  Service storage metrics " + inventory_error(error))
    } noraise {
      Value(metrics) => {
        println("  Service storage metrics " + metrics.resource.uri)
        println(
          "    compression_saved_bytes=\{reported(metrics.compression_savings_bytes)} dedup_saved_bytes=\{reported(metrics.deduplication_savings_bytes)} thin_provisioning_saved_bytes=\{reported(metrics.thin_provisioning_savings_bytes)}",
        )
        try metrics.io_statistics() catch {
          error =>
            println("    Service I/O statistics " + inventory_error(error))
        } noraise {
          Value(stats) =>
            println(
              "    io_read_KiB=\{reported(stats.read_io_kib)} io_writes=\{reported(stats.write_io_requests)} non_io_requests=\{reported(stats.non_io_requests)} write_time=\{reported(stats.write_io_request_time)}",
            )
          Missing | Null => ()
        }
      }
      Missing | Null => ()
    }
    for drive in readable(storage_service.drives(client)) {
      println(
        "  Service drive \{drive.resource.uri} capacity_bytes=\{reported(drive.capacity_bytes)} block_bytes=\{reported(drive.block_size_bytes())} protocol=\{reported(drive.protocol)} media=\{reported(drive.media_type)}",
      )
      print_drive_encryption(drive, "    ")
    }
    for volume in readable(storage_service.volumes(client)) {
      println(
        "  Service volume \{volume.resource.uri} capacity_bytes=\{reported(volume.capacity_bytes)} raid=\{reported(volume.raid_type)} volume_type=\{reported(volume.volume_type)}",
      )
      print_volume_geometry(volume, "    ")
      print_volume_ana_group_id(volume, "    ")
      print_volume_encryption(volume, "    ")
      print_volume_capacity_breakdown(volume, "    ")
      print_low_space_thresholds("    ", () => {
        volume.low_space_warning_threshold_percents()
      })
      print_volume_nvme_namespace(volume, "    ")
      print_volume_nvme_format_report(volume, "    ")
      print_volume_nvme_features(volume, "    ")
      print_volume_providing_pool(volume, "    ")
      print_volume_class_of_service(client, volume, "    ")
      print_volume_replication(volume, "    ")
      print_volume_cache_observations(volume, "    ")
      print_volume_operation_observations(volume, "    ")
      print_capacity_sources(
        "    ",
        "Volume",
        () => volume.capacity_sources_count(),
        () => volume.capacity_sources(),
      )
    }
    for pool in readable(storage_service.storage_pools(client)) {
      println(
        "  Storage pool \{pool.resource.uri} health=\{reported_health(pool.status)}",
      )
      print_declared_role_uris("    ", "pool dedicated spare", () => {
        pool.dedicated_spare_drive_uris()
      })
      print_pool_topology(client, pool, "    ")
      match pool.capacity {
        Value(capacity) => {
          println(
            "    thin_provisioned=\{reported(capacity.is_thin_provisioned)}",
          )
          print_pool_capacity_bucket("    ", "data", capacity.data)
          print_pool_capacity_bucket("    ", "metadata", capacity.metadata)
          print_pool_capacity_bucket("    ", "snapshot", capacity.snapshot)
        }
        Missing => println("    capacity not reported")
        Null => println("    capacity null")
      }
      print_pool_remaining_capacity(pool, "    ")
      print_low_space_thresholds("    ", () => {
        pool.low_space_warning_threshold_percents()
      })
      print_pool_replacement_observations(pool, "    ")
      print_capacity_sources(
        "    ",
        "Pool",
        () => pool.capacity_sources_count(),
        () => pool.capacity_sources(),
      )
      try pool.metrics(client) catch {
        error => println("    Pool metrics " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          println("    Pool metrics " + metrics.resource.uri)
          println(
            "      lifetime_correctable_reads=\{reported(metrics.correctable_io_read_error_count)} lifetime_correctable_writes=\{reported(metrics.correctable_io_write_error_count)} lifetime_uncorrectable_reads=\{reported(metrics.uncorrectable_io_read_error_count)} lifetime_uncorrectable_writes=\{reported(metrics.uncorrectable_io_write_error_count)}",
          )
          println(
            "      compression_saved_bytes=\{reported(metrics.compression_savings_bytes)} dedup_saved_bytes=\{reported(metrics.deduplication_savings_bytes)} thin_provisioning_saved_bytes=\{reported(metrics.thin_provisioning_savings_bytes)}",
          )
          try metrics.io_statistics() catch {
            error =>
              println("      Pool I/O statistics " + inventory_error(error))
          } noraise {
            Value(stats) => {
              println(
                "      io_reads=\{reported(stats.read_io_requests)} io_writes=\{reported(stats.write_io_requests)} non_io_requests=\{reported(stats.non_io_requests)} read_hits=\{reported(stats.read_hit_io_requests)} write_hits=\{reported(stats.write_hit_io_requests)}",
              )
              println(
                "      io_read_KiB=\{reported(stats.read_io_kib)} io_written_KiB=\{reported(stats.write_io_kib)} read_time=\{reported(stats.read_io_request_time)} write_time=\{reported(stats.write_io_request_time)} non_io_time=\{reported(stats.non_io_request_time)}",
              )
            }
            Missing | Null => ()
          }
        }
        Missing | Null => ()
      }
      let allocated = pool.allocated_volumes_uri()
      println("    declared_allocated_volumes=\{reported(allocated)}")
      if allocated is Value(_) {
        for volume in readable(pool.allocated_volumes(client)) {
          println(
            "    Allocated volume \{volume.resource.uri} capacity_bytes=\{reported(volume.capacity_bytes)} raid=\{reported(volume.raid_type)} volume_type=\{reported(volume.volume_type)}",
          )
        }
      }
    }
  }
  let systems_by_chassis : Map[String, Array[String]] = Map([])
  let components : Map[String, Array[ComponentMatch]] = Map([])
  let drives : Array[@moonredfish.Drive] = []
  let seen_drives : Map[String, Bool] = Map([])
  let controllers : Array[@moonredfish.StorageController] = []
  let seen_controllers : Map[String, Bool] = Map([])
  for system in readable(client.list_systems(root)) {
    let context : InventoryContext = {
      uri: system.resource.uri,
      declaring_systems: [],
      by_component: components,
    }
    context.record(system.resource.uri, "read")
    println("System " + system.resource.uri)
    try system.managing_manager_uris() catch {
      error => println("  Managing managers " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared managing manager " + path)
        }
      Missing | Null => ()
    }
    match system.chassis_links() {
      Missing => println("  Chassis links not reported")
      Null => println("  Chassis links null")
      Value([]) => println("  No declared chassis")
      Value(uris) =>
        for uri in uris {
          println("  Declared chassis " + uri)
          let owners = systems_by_chassis.get_or_init(uri, () => [])
          if !owners.contains(system.resource.uri) {
            owners.push(system.resource.uri)
          }
        }
    }
    for
      cpu in context.members(
        system.processors(client),
        cpu => Some(cpu.resource),
        error_prefix="  CPU inventory: ",
      ) {
      if cpu.processor_type is Value("CPU") {
        println(
          "  CPU \{reported(cpu.model)} cores=\{reported(cpu.total_cores)} uri=\{cpu.resource.uri}",
        )
        try cpu.metrics(client) catch {
          error => println("    Processor metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            context.record(metrics.resource.uri, "read")
            println("    Processor metrics " + metrics.resource.uri)
            println(
              "      operating_MHz=\{reported(metrics.operating_speed_mhz)} average_MHz=\{reported(metrics.average_frequency_mhz)} rated_max_MHz=\{reported(cpu.max_speed_mhz)}",
            )
            println(
              "      throttle_headroom_C=\{reported(metrics.throttling_headroom_celsius)} power_limit_duration=\{reported(metrics.power_limit_throttle_duration)} thermal_limit_duration=\{reported(metrics.thermal_limit_throttle_duration)}",
            )
          }
          Missing | Null => ()
        }
        print_component_environment("CPU", "    ", async fn() {
          cpu.environment_metrics(client)
        })
        print_component_assembly("CPU assembly", "    ", async fn() {
          cpu.assembly(client)
        })
      }
    }
    for
      dimm in context.members(
        system.memory(client),
        dimm => Some(dimm.resource),
        error_prefix="  DIMM inventory: ",
      ) {
      println(
        "  DIMM \{reported(dimm.device_locator)} capacity_MiB=\{reported(dimm.capacity_mib)} uri=\{dimm.resource.uri}",
      )
      try dimm.metrics(client) catch {
        error => println("    Memory metrics " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          context.record(metrics.resource.uri, "read")
          println("    Memory metrics " + metrics.resource.uri)
          println(
            "      bandwidth_percent=\{reported(metrics.bandwidth_percent)} operating_speed_reported=\{reported(metrics.operating_speed_reported)}",
          )
          if metrics.current_period is Value(current) {
            println(
              "      current_period correctable_ECC=\{reported(current.correctable_ecc_error_count)} uncorrectable_ECC=\{reported(current.uncorrectable_ecc_error_count)}",
            )
          }
          if metrics.lifetime is Value(lifetime) {
            println(
              "      lifetime correctable_ECC=\{reported(lifetime.correctable_ecc_error_count)} uncorrectable_ECC=\{reported(lifetime.uncorrectable_ecc_error_count)}",
            )
          }
        }
        Missing | Null => ()
      }
      print_component_environment("DIMM", "    ", async fn() {
        dimm.environment_metrics(client)
      })
      print_component_assembly("DIMM assembly", "    ", async fn() {
        dimm.assembly(client)
      })
    }
    for
      card in context.members(system.pcie_devices(client), card => {
        Some(card.resource)
      }) {
      println("  PCIe device " + card.resource.uri)
      try card.slot() catch {
        error => println("    PCIe slot " + inventory_error(error))
      } noraise {
        Value(slot) => {
          let state = match card.status {
            Value(status) => reported(status.state)
            Null => "null"
            Missing => "not reported"
          }
          println(
            "    PCIe slot label=\{reported(slot.service_label)} device_state=\{state} type=\{reported(slot.slot_type)} max_generation=\{reported(slot.pcie_type)} max_lanes=\{reported(slot.lanes)} lane_splitting=\{reported(slot.lane_splitting)} hot_pluggable=\{reported(slot.hot_pluggable)}",
          )
        }
        Missing | Null => ()
      }
      if card.pcie_interface is Value(connection) {
        println(
          "    PCIe connection negotiated_generation=\{reported(connection.pcie_type)} lanes_in_use=\{reported(connection.lanes_in_use)}",
        )
      }
      try card.environment_metrics(client) catch {
        error =>
          println("    PCIe device environment " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          println("    PCIe device environment " + metrics.resource.uri)
          println(
            "      device_C=\{reported_reading(metrics.temperature_celsius)} power_W=\{reported_reading(metrics.power_watts)}",
          )
        }
        Missing | Null => ()
      }
      try card.connected_pcie_ports(client) catch {
        error => println("    Connected PCIe ports " + inventory_error(error))
      } noraise {
        result =>
          for port in readable(result) {
            println(
              "    Connected PCIe port \{port.resource.uri} link=\{reported(port.link_status)} speed_Gbps=\{reported(port.current_speed_gbps)}",
            )
            try port.metrics(client) catch {
              error =>
                println("      PCIe port metrics " + inventory_error(error))
            } noraise {
              Value(metrics) => {
                try metrics.pcie_metrics() catch {
                  error =>
                    println(
                      "      PCIe port counters " + inventory_error(error),
                    )
                } noraise {
                  Value(pcie) => {
                    println("      PCIe port counters " + metrics.resource.uri)
                    println(
                      "        read_tlp_bytes=\{reported(pcie.outbound_read_tlp_bytes)} read_tlps=\{reported(pcie.outbound_read_tlp_count)} write_tlp_bytes=\{reported(pcie.outbound_write_tlp_bytes)} write_tlps=\{reported(pcie.outbound_write_tlp_count)} completion_tlp_bytes=\{reported(pcie.outbound_completion_tlp_bytes)} completion_tlps=\{reported(pcie.outbound_completion_tlp_count)}",
                    )
                    println(
                      "        completion_credit_drops=\{reported(pcie.completion_credit_exhaustion_drops)} non_posted_credit_drops=\{reported(pcie.np_credit_exhaustion_drops)} tag_unavailable_drops=\{reported(pcie.tag_unavailability_drops)}",
                    )
                  }
                  Missing | Null => ()
                }
                try metrics.pcie_errors() catch {
                  error =>
                    println("      PCIe port errors " + inventory_error(error))
                } noraise {
                  Value(counts) => {
                    println(
                      "        correctable_errors=\{reported(counts.correctable_error_count)} non_fatal_errors=\{reported(counts.non_fatal_error_count)} fatal_errors=\{reported(counts.fatal_error_count)}",
                    )
                    println(
                      "        bad_dllps=\{reported(counts.bad_dllp_count)} bad_tlps=\{reported(counts.bad_tlp_count)} credit_timeouts=\{reported(counts.flow_control_timeout_errors)} recovery_transitions=\{reported(counts.l0_to_recovery_count)}",
                    )
                    println(
                      "        nak_received=\{reported(counts.nak_received_count)} nak_sent=\{reported(counts.nak_sent_count)} replays=\{reported(counts.replay_count)} replay_rollovers=\{reported(counts.replay_rollover_count)} unsupported_requests=\{reported(counts.unsupported_request_count)}",
                    )
                  }
                  Missing | Null => ()
                }
              }
              Missing | Null => ()
            }
          }
      }
      for
        func in context.members(card.pcie_functions(client), func => {
          Some(func.resource)
        }) {
        println("    PCIe function " + func.resource.uri)
        try func.network_device_function_uris() catch {
          error =>
            println(
              "      Declared network functions " + inventory_error(error),
            )
        } noraise {
          Value(uris) =>
            for uri in uris {
              println("      Declared network device function " + uri)
            }
          Missing | Null => ()
        }
        for
          disk in context.members(func.drives(client), disk => {
            Some(disk.resource)
          }) {
          record_once(drives, seen_drives, disk, disk.resource.uri)
          println(
            "      drive \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())}",
          )
        }
      }
      print_component_assembly("PCIe assembly", "  ", async fn() {
        card.assembly(client)
      })
    }
    for
      storage in context.members(system.storage(client), storage => {
        Some(storage.resource)
      }) {
      println("  Storage " + storage.resource.uri)
      print_declared_role_uris("    ", "storage enclosure", () => {
        storage.enclosure_uris()
      })
      print_declared_role_uris("    ", "hosting storage system", () => {
        storage.hosting_storage_system_uris()
      })
      try storage.metrics(client) catch {
        error => println("    Subsystem metrics " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          println("    Subsystem metrics " + metrics.resource.uri)
          println(
            "      compression_saved_bytes=\{reported(metrics.compression_savings_bytes)} dedup_saved_bytes=\{reported(metrics.deduplication_savings_bytes)} thin_provisioning_saved_bytes=\{reported(metrics.thin_provisioning_savings_bytes)}",
          )
          try metrics.io_statistics() catch {
            error =>
              println(
                "      Subsystem I/O statistics " + inventory_error(error),
              )
          } noraise {
            Value(stats) =>
              println(
                "      io_reads=\{reported(stats.read_io_requests)} io_writes=\{reported(stats.write_io_requests)} io_read_KiB=\{reported(stats.read_io_kib)} read_time=\{reported(stats.read_io_request_time)}",
              )
            Missing | Null => ()
          }
        }
        Missing | Null => ()
      }
      for
        controller in context.members(
          storage.controllers(client),
          controller => Some(controller.resource),
          error_prefix="    subsystem controllers: ",
        ) {
        let uri = controller.resource.uri
        record_once(controllers, seen_controllers, controller, uri)
        println(
          "    Subsystem controller \{uri} model=\{reported(controller.model)} firmware=\{reported(controller.firmware_version)}",
        )
      }
      let disks = context.members(storage.drives(client), disk => {
        Some(disk.resource)
      }) catch {
        error => {
          println("    direct drive inventory: " + inventory_error(error))
          []
        }
      }
      for disk in disks {
        record_once(drives, seen_drives, disk, disk.resource.uri)
        println(
          "    direct drive \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())}",
        )
      }
      for
        volume in context.members(storage.volumes(client), volume => {
          Some(volume.resource)
        }) {
        println(
          "    Volume \{volume.resource.uri} \{reported(volume.raid_type)}",
        )
        print_volume_geometry(volume, "      ")
        print_volume_ana_group_id(volume, "      ")
        print_volume_encryption(volume, "      ")
        print_volume_capacity_breakdown(volume, "      ")
        print_low_space_thresholds("      ", () => {
          volume.low_space_warning_threshold_percents()
        })
        print_volume_nvme_namespace(volume, "      ")
        print_volume_nvme_format_report(volume, "      ")
        print_volume_nvme_features(volume, "      ")
        print_volume_providing_pool(volume, "      ")
        print_volume_class_of_service(client, volume, "      ")
        print_volume_replication(volume, "      ")
        print_volume_cache_observations(volume, "      ")
        print_volume_operation_observations(volume, "      ")
        print_capacity_sources(
          "      ",
          "Volume",
          () => volume.capacity_sources_count(),
          () => volume.capacity_sources(),
        )
        try volume.metrics(client) catch {
          error => println("      Volume metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            println("      Volume metrics " + metrics.resource.uri)
            println(
              "        lifetime_correctable_reads=\{reported(metrics.correctable_io_read_error_count)} lifetime_correctable_writes=\{reported(metrics.correctable_io_write_error_count)} lifetime_uncorrectable_reads=\{reported(metrics.uncorrectable_io_read_error_count)} lifetime_uncorrectable_writes=\{reported(metrics.uncorrectable_io_write_error_count)}",
            )
            println(
              "        compression_saved_bytes=\{reported(metrics.compression_savings_bytes)} dedup_saved_bytes=\{reported(metrics.deduplication_savings_bytes)} thin_provisioning_saved_bytes=\{reported(metrics.thin_provisioning_savings_bytes)}",
            )
            try metrics.io_statistics() catch {
              error =>
                println(
                  "        Volume I/O statistics " + inventory_error(error),
                )
            } noraise {
              Value(stats) =>
                println(
                  "        io_reads=\{reported(stats.read_io_requests)} io_writes=\{reported(stats.write_io_requests)} io_read_KiB=\{reported(stats.read_io_kib)} io_written_KiB=\{reported(stats.write_io_kib)} read_time=\{reported(stats.read_io_request_time)}",
                )
              Missing | Null => ()
            }
          }
          Missing | Null => ()
        }
        for
          disk in context.members(
            volume.drives(client),
            disk => Some(disk.resource),
            error_prefix="      member drives: ",
          ) {
          record_once(drives, seen_drives, disk, disk.resource.uri)
          println(
            "      member \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())} capacity_bytes=\{reported(disk.capacity_bytes)}",
          )
        }
        for
          disk in context.members(
            volume.dedicated_spare_drives(client),
            disk => Some(disk.resource),
            error_prefix="      dedicated spare drives: ",
          ) {
          record_once(drives, seen_drives, disk, disk.resource.uri)
          println(
            "      spare \{disk.resource.uri} block_bytes=\{reported(disk.block_size_bytes())} capacity_bytes=\{reported(disk.capacity_bytes)}",
          )
        }
        for
          controller in context.members(volume.controllers(client), controller => {
            Some(controller.resource)
          }) {
          record_once(
            controllers,
            seen_controllers,
            controller,
            controller.resource.uri,
          )
          println(
            "      controller \{reported(controller.model)} firmware=\{reported(controller.firmware_version)}",
          )
        }
      }
      try storage.storage_pools(client) catch {
        error => println("    Subsystem pools " + inventory_error(error))
      } noraise {
        inventory =>
          for pool in readable(inventory) {
            println(
              "    Subsystem pool \{pool.resource.uri} health=\{reported_health(pool.status)}",
            )
            if pool.capacity is Value(capacity) {
              print_pool_capacity_bucket("      ", "data", capacity.data)
            }
            print_declared_role_uris("      ", "pool dedicated spare", () => {
              pool.dedicated_spare_drive_uris()
            })
            print_pool_topology(client, pool, "      ")
            print_pool_remaining_capacity(pool, "      ")
            print_low_space_thresholds("      ", () => {
              pool.low_space_warning_threshold_percents()
            })
            print_pool_replacement_observations(pool, "      ")
            print_capacity_sources(
              "      ",
              "Pool",
              () => pool.capacity_sources_count(),
              () => pool.capacity_sources(),
            )
          }
      }
    }
  }
  for drive in drives {
    let uri = drive.resource.uri
    print_drive_encryption(drive, "")
    print_drive_spare_observations(drive)
    print_drive_operation_observations(drive)
    try drive.containing_chassis_uri() catch {
      error =>
        println("Drive \{uri} chassis declaration " + inventory_error(error))
    } noraise {
      Value(path) => println("Drive \{uri} declared chassis \{path}")
      Missing | Null => ()
    }
    try drive.storage_subsystem_uri() catch {
      error =>
        println("Drive \{uri} storage declaration " + inventory_error(error))
    } noraise {
      Value(path) => println("Drive \{uri} declared storage subsystem \{path}")
      Missing | Null => ()
    }
    try drive.storage_pool_uris() catch {
      error =>
        println("Drive \{uri} pool declarations " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("Drive \{uri} declared storage pool \{path}")
        }
      Missing | Null => ()
    }
    print_declared_role_uris("", "drive \{uri} PCIe function", () => {
      drive.pcie_function_uris()
    })
    print_declared_role_uris("", "drive \{uri} network function", () => {
      drive.network_device_function_uris()
    })
    try drive.active_software_image(client) catch {
      error => println("Drive \{uri} active firmware " + inventory_error(error))
    } noraise {
      Value(image) =>
        println(
          "Drive \{uri} active firmware \{image.resource.uri} version=\{reported(image.version)} updateable=\{reported(image.updateable)}",
        )
      Missing | Null => ()
    }
    print_declared_role_uris("", "drive \{uri} applicable firmware", () => {
      drive.software_image_uris()
    })
    try drive.metrics(client) catch {
      error => println("Drive metrics \{uri} " + inventory_error(error))
    } noraise {
      Value(metrics) => {
        println("Drive metrics \{uri} via " + metrics.resource.uri)
        println(
          "  read_KiB=\{reported(metrics.read_io_kibibytes)} write_KiB=\{reported(metrics.write_io_kibibytes)} power_on_hours=\{reported(metrics.power_on_hours)}",
        )
        println(
          "  bad_blocks=\{reported(metrics.bad_block_count)} correctable_read_errors=\{reported(metrics.correctable_read_error_count)} uncorrectable_write_errors=\{reported(metrics.uncorrectable_write_error_count)}",
        )
        print_nvme_smart(() => metrics.nvme_smart())
      }
      Missing | Null => ()
    }
    print_component_environment("Drive", "", async fn() {
      drive.environment_metrics(client)
    })
    print_component_assembly("Drive assembly", "", async fn() {
      drive.assembly(client)
    })
  }
  for controller in controllers {
    print_controller_capabilities(controller)
    print_controller_cache_summary(controller)
    print_controller_rates(controller)
    print_controller_nvme_queues(controller)
    print_controller_nvme_placement(controller)
    print_controller_nvme_ana(controller)
    let uri = controller.resource.uri
    try controller.metrics(client) catch {
      error => println("Controller metrics \{uri} " + inventory_error(error))
    } noraise {
      Value(metrics) => {
        println("Controller metrics \{uri} via " + metrics.resource.uri)
        println(
          "  correctable_ECC=\{reported(metrics.correctable_ecc_error_count)} uncorrectable_ECC=\{reported(metrics.uncorrectable_ecc_error_count)}",
        )
        println(
          "  correctable_parity=\{reported(metrics.correctable_parity_error_count)} uncorrectable_parity=\{reported(metrics.uncorrectable_parity_error_count)} state_changes=\{reported(metrics.state_change_count)}",
        )
        print_nvme_smart(() => metrics.nvme_smart())
      }
      Missing | Null => ()
    }
    print_component_environment("Controller", "", async fn() {
      controller.environment_metrics(client)
    })
    print_component_assembly("Controller assembly", "", async fn() {
      controller.assembly(client)
    })
  }
  let chassis_items = readable(client.list_chassis(root))
  for chassis in chassis_items {
    let context : InventoryContext = {
      uri: chassis.resource.uri,
      declaring_systems: systems_by_chassis
      .get(chassis.resource.uri)
      .unwrap_or([]),
      by_component: components,
    }
    context.record(chassis.resource.uri, "read")
    println(
      "Chassis \{chassis.resource.uri} health=\{reported_health(chassis.status)}",
    )
    println("  Health rollup=\{reported_health_rollup(chassis.status)}")
    match systems_by_chassis.get(chassis.resource.uri) {
      Some(owners) =>
        for system in owners {
          println("  Declared by system " + system)
        }
      None => println("  No readable system declared this chassis")
    }
    try chassis.managing_manager_uris() catch {
      error => println("  Managing managers " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared managing manager " + path)
        }
      Missing | Null => ()
    }
    try chassis.contained_manager_uris() catch {
      error => println("  Contained managers " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared contained manager " + path)
        }
      Missing | Null => ()
    }
    try chassis.parent_chassis_uri() catch {
      error => println("  Parent chassis " + inventory_error(error))
    } noraise {
      Value(path) => println("  Declared parent chassis " + path)
      Missing | Null => ()
    }
    try chassis.child_chassis_uris() catch {
      error => println("  Child chassis " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared child chassis " + path)
        }
      Missing | Null => ()
    }
    try chassis.contained_system_uris() catch {
      error => println("  Contained systems " + inventory_error(error))
    } noraise {
      Value(paths) =>
        for path in paths {
          println("  Declared directly contained system " + path)
        }
      Missing | Null => ()
    }
    try chassis.facility_uri() catch {
      error => println("  Facility declaration " + inventory_error(error))
    } noraise {
      Value(path) => println("  Declared containing facility " + path)
      Missing | Null => ()
    }
    try chassis.power_distribution_uri() catch {
      error => println("  Chassis power distribution " + inventory_error(error))
    } noraise {
      Value(path) => println("  Declared contained distribution " + path)
      Missing | Null => ()
    }
    print_declared_role_uris("  ", "supplying outlet", () => {
      chassis.power_outlet_uris()
    })
    print_declared_role_uris("  ", "direct chassis fan", () => {
      chassis.fan_uris()
    })
    print_declared_role_uris("  ", "supplying power supply", () => {
      chassis.power_supply_uris()
    })
    print_declared_role_uris("  ", "connected cooling loop", () => {
      chassis.connected_cooling_loop_uris()
    })
    print_chassis_cooling_links(chassis, cooling_snapshot)
    try chassis.assembly(client) catch {
      error => println("  Assembly " + inventory_error(error))
    } noraise {
      Value(assembly) => {
        context.record(assembly.resource.uri, "read")
        print_assembly_catalog("Assembly", "  ", assembly)
      }
      Missing | Null => ()
    }
    for
      adapter in context.members(chassis.network_adapters(client), adapter => {
        Some(adapter.resource)
      }) {
      try adapter.metrics(client) catch {
        error => println("  Network adapter metrics " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          println("  Network adapter metrics " + metrics.resource.uri)
          println(
            "    cpu_percent=\{reported(metrics.cpu_core_percent)} bus_rx_percent=\{reported(metrics.host_bus_rx_percent)} bus_tx_percent=\{reported(metrics.host_bus_tx_percent)}",
          )
          println(
            "    rx_bytes=\{reported(metrics.rx_bytes)} tx_bytes=\{reported(metrics.tx_bytes)} rx_unicast_frames=\{reported(metrics.rx_unicast_frames)} tx_unicast_frames=\{reported(metrics.tx_unicast_frames)} rx_multicast_frames=\{reported(metrics.rx_multicast_frames)} tx_multicast_frames=\{reported(metrics.tx_multicast_frames)}",
          )
          println(
            "    ncsi_rx_bytes=\{reported(metrics.ncsi_rx_bytes)} ncsi_tx_bytes=\{reported(metrics.ncsi_tx_bytes)} ncsi_rx_frames=\{reported(metrics.ncsi_rx_frames)} ncsi_tx_frames=\{reported(metrics.ncsi_tx_frames)}",
          )
        }
        Missing | Null => ()
      }
      try adapter.environment_metrics(client) catch {
        error =>
          println("  Network adapter environment " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          println("  Network adapter environment " + metrics.resource.uri)
          println(
            "    device_C=\{reported_reading(metrics.temperature_celsius)} power_W=\{reported_reading(metrics.power_watts)}",
          )
        }
        Missing | Null => ()
      }
      for function in readable(adapter.network_device_functions(client)) {
        println(
          "  Network device function \{function.resource.uri} technology=\{reported(function.technology)} device_enabled=\{reported(function.device_enabled)} health=\{reported_health(function.status)}",
        )
        println(
          "    capabilities=\{reported_nullable_names(function.capabilities)} virtual_functions_enabled=\{reported(function.virtual_functions_enabled)} max_virtual_functions=\{reported(function.max_virtual_functions)}",
        )
        try function.assigned_port_uri() catch {
          error => println("    Assigned port " + inventory_error(error))
        } noraise {
          assignment =>
            println("    declared_assigned_port=" + reported(assignment))
        }
        try function.pcie_function_uri() catch {
          error =>
            println("    Associated PCIe function " + inventory_error(error))
        } noraise {
          association =>
            println("    declared_pcie_function=" + reported(association))
        }
        try function.metrics(client) catch {
          error => println("    Function metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            println("    Function metrics " + metrics.resource.uri)
            println(
              "      rx_bytes=\{reported(metrics.rx_bytes)} tx_bytes=\{reported(metrics.tx_bytes)} rx_frames=\{reported(metrics.rx_frames)} tx_frames=\{reported(metrics.tx_frames)}",
            )
            println(
              "      rx_unicast_frames=\{reported(metrics.rx_unicast_frames)} tx_unicast_frames=\{reported(metrics.tx_unicast_frames)} rx_multicast_frames=\{reported(metrics.rx_multicast_frames)} tx_multicast_frames=\{reported(metrics.tx_multicast_frames)}",
            )
            println(
              "      rx_queue_depth_percent=\{reported(metrics.rx_avg_queue_depth_percent)} tx_queue_depth_percent=\{reported(metrics.tx_avg_queue_depth_percent)} rx_queues_full=\{reported(metrics.rx_queues_full)} tx_queues_full=\{reported(metrics.tx_queues_full)} rx_queues_empty=\{reported(metrics.rx_queues_empty)} tx_queues_empty=\{reported(metrics.tx_queues_empty)}",
            )
          }
          Missing | Null => ()
        }
      }
      for port in readable(adapter.ports(client)) {
        try port.metrics(client) catch {
          error => println("  Physical port metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            println(
              "  Physical port metrics \{metrics.resource.uri} link=\{reported(port.link_status)} speed_Gbps=\{reported(port.current_speed_gbps)}",
            )
            println(
              "    rx_bytes=\{reported(metrics.rx_bytes)} tx_bytes=\{reported(metrics.tx_bytes)} rx_errors=\{reported(metrics.rx_errors)} tx_errors=\{reported(metrics.tx_errors)}",
            )
            try metrics.networking() catch {
              error => println("    Port networking " + inventory_error(error))
            } noraise {
              Value(stats) => {
                println(
                  "    rx_frames=\{reported(stats.rx_frames)} tx_frames=\{reported(stats.tx_frames)} rx_discards=\{reported(stats.rx_discards)} tx_discards=\{reported(stats.tx_discards)} rx_fcs_errors=\{reported(stats.rx_fcs_errors)}",
                )
                println(
                  "    rx_unicast_frames=\{reported(stats.rx_unicast_frames)} tx_unicast_frames=\{reported(stats.tx_unicast_frames)} rx_multicast_frames=\{reported(stats.rx_multicast_frames)} tx_multicast_frames=\{reported(stats.tx_multicast_frames)} rx_broadcast_frames=\{reported(stats.rx_broadcast_frames)} tx_broadcast_frames=\{reported(stats.tx_broadcast_frames)}",
                )
              }
              Missing | Null => ()
            }
            try metrics.transceivers() catch {
              error =>
                println("    Port transceivers " + inventory_error(error))
            } noraise {
              Value(transceivers) =>
                for index, transceiver in transceivers {
                  println(
                    "    Transceiver index=\{index} rx_input_mW=\{reported(transceiver.rx_input_power_milliwatts)} tx_output_mW=\{reported(transceiver.tx_output_power_milliwatts)} tx_bias_mA=\{reported(transceiver.tx_bias_current_milliamps)} supply_V=\{reported(transceiver.supply_voltage)} wavelength_nm=\{reported(transceiver.wavelength_nanometers)}",
                  )
                  try transceiver.by_lane() catch {
                    error =>
                      println(
                        "      Transceiver lanes " + inventory_error(error),
                      )
                  } noraise {
                    Value(lanes) =>
                      for lane in lanes {
                        println(
                          "      lane_id=\{reported(lane.lane_id)} rx_input_mW=\{reported(lane.rx_input_power_milliwatts)} tx_output_mW=\{reported(lane.tx_output_power_milliwatts)} tx_bias_mA=\{reported(lane.tx_bias_current_milliamps)}",
                        )
                      }
                    Missing | Null => ()
                  }
                }
              Missing | Null => ()
            }
          }
          Missing | Null => ()
        }
        try port.environment_metrics(client) catch {
          error =>
            println("  Physical port environment " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            println("  Physical port environment " + metrics.resource.uri)
            println(
              "    device_C=\{reported_reading(metrics.temperature_celsius)} power_W=\{reported_reading(metrics.power_watts)}",
            )
          }
          Missing | Null => ()
        }
      }
      print_component_assembly("Network adapter assembly", "  ", async fn() {
        adapter.assembly(client)
      })
    }
    try client.environment_metrics(chassis.resource) catch {
      error => println("  Environment metrics " + inventory_error(error))
    } noraise {
      Value(metrics) => {
        context.record(metrics.resource.uri, "read")
        println("  Environment metrics " + metrics.resource.uri)
        println(
          "    ambient_C=\{reported_reading(metrics.ambient_temperature_celsius)} device_C=\{reported_reading(metrics.temperature_celsius)} humidity_percent=\{reported_reading(metrics.humidity_percent)}",
        )
        println(
          "    total_W=\{reported_reading(metrics.power_watts)} energy_J=\{reported_reading(metrics.energy_joules)} energy_kWh=\{reported_reading(metrics.energy_kwh)}",
        )
      }
      Missing | Null => ()
    }
    for
      detector in context.members(chassis.leak_detectors(client), detector => {
        Some(detector.resource)
      }) {
      println(
        "  Leak detector \{detector.resource.uri} type=\{reported(detector.detector_type)} enabled=\{reported(detector.enabled)} state=\{reported(detector.detector_state)} health=\{reported_health(detector.status)}",
      )
      println(
        "    measured_A=\{reported_reading(detector.current_amps)} measured_V=\{reported_reading(detector.voltage_volts)}",
      )
    }
    if client.power_subsystem(chassis.resource) is Value(power) {
      context.record(power.uri, "read")
      print_power_budget(power)
      let inventory = client.list_power_supplies(power)
      let health_by_uri : Map[String, String] = Map([])
      let supplies = context.members(inventory, supply => supply.resource)
      for supply in supplies {
        let health = reported_health(supply.status)
        if supply.resource is Some(source) {
          health_by_uri[source.uri] = health
        }
        println(
          "  PSU \{reported(supply.id)} rated_W=\{reported(supply.power_capacity_watts)} health=\{health}",
        )
      }
      print_redundancy_groups(
        "Power supply",
        power.power_supply_redundancy(),
        health_by_uri,
        inventory.failures,
      )
      for supply in supplies {
        let id = reported(supply.id)
        try supply.metrics(client) catch {
          error =>
            println("  Power supply metrics \{id} " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            context.record(metrics.resource.uri, "read")
            println("  Power supply metrics \{id} " + metrics.resource.uri)
            println(
              "    input_W=\{reported_reading(metrics.input_power_watts)} output_W=\{reported_reading(metrics.output_power_watts)} temperature_C=\{reported_reading(metrics.temperature_celsius)} metrics_health=\{reported_health(metrics.status)}",
            )
            if metrics.rail_power_watts is Value(rails) {
              for index, rail in rails {
                println("    rail[\{index}] output_W=\{reported(rail.reading)}")
              }
            }
          }
          Missing | Null => ()
        }
      }
      for supply in supplies {
        let id = reported(supply.id)
        print_component_assembly("PSU \{id} assembly", "  ", async fn() {
          supply.assembly(client)
        })
      }
      for
        battery in context.members(client.list_batteries(power), battery => {
          Some(battery.resource)
        }) {
        println(
          "  Battery \{battery.resource.uri} charge_state=\{reported(battery.charge_state)} reported_actual_Wh=\{reported(battery.capacity_actual_watt_hours)} rated_Wh=\{reported(battery.capacity_rated_watt_hours)} state_of_health_percent=\{reported_reading(battery.state_of_health_percent)} health=\{reported_health(battery.status)}",
        )
        print_protected_components(
          "memory",
          () => battery.protected_memory_links(),
          components,
        )
        print_protected_components(
          "controller",
          () => battery.protected_storage_controller_links(),
          components,
        )
        try battery.metrics(client) catch {
          error => println("    Battery metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            context.record(metrics.resource.uri, "read")
            println("    Battery metrics " + metrics.resource.uri)
            println(
              "      charge_percent=\{reported_reading(metrics.charge_percent)} stored_charge_Ah=\{reported_reading(metrics.stored_charge_amp_hours)} stored_energy_Wh=\{reported_reading(metrics.stored_energy_watt_hours)} temperature_C=\{reported_reading(metrics.temperature_celsius)}",
            )
          }
          Missing | Null => ()
        }
        let id = battery.resource.id.unwrap_or("not reported")
        print_component_assembly("Battery \{id} assembly", "    ", async fn() {
          battery.assembly(client)
        })
      }
    }
    if client.thermal_subsystem(chassis.resource) is Value(thermal) {
      context.record(thermal.uri, "read")
      try client.thermal_metrics(thermal) catch {
        error => println("  Thermal metrics " + inventory_error(error))
      } noraise {
        Value(metrics) => {
          context.record(metrics.resource.uri, "read")
          println("  Thermal metrics " + metrics.resource.uri)
          if metrics.temperature_summary_celsius is Value(summary) {
            println(
              "    intake_C=\{reported_reading(summary.intake)} exhaust_C=\{reported_reading(summary.exhaust)}",
            )
          }
          println(
            "    reported_temperature_count=\{reported(metrics.temperature_readings_count)} airflow_m3_per_min=\{reported_reading(metrics.airflow_cubic_meters_per_minute)}",
          )
          if metrics.heater_summary is Value(totals) {
            println(
              "    reported_heater_totals pre_power_on_s=\{reported(totals.pre_power_on_seconds)} runtime_s=\{reported(totals.runtime_seconds)}",
            )
          }
        }
        Missing | Null => ()
      }
      try client.leak_detection(thermal) catch {
        error => println("  Leak detection " + inventory_error(error))
      } noraise {
        Value(summary) => {
          context.record(summary.resource.uri, "read")
          println(
            "  Leak detection \{summary.resource.uri} health=\{reported_health(summary.status)}",
          )
          for group in summary.groups.value().unwrap_or([]) {
            println(
              "    Leak group \{reported(group.group_name)} humidity_percent=\{reported_reading(group.humidity_percent)} reported_detectors=\{reported(group.reported_detector_count)} health=\{reported_health(group.status)}",
            )
            for detector in group.detectors.value().unwrap_or([]) {
              println(
                "      Detector \{reported(detector.device_name)} state=\{reported(detector.state)}",
              )
            }
          }
        }
        Missing | Null => ()
      }
      let inventory = client.list_fans(thermal)
      let health_by_uri : Map[String, String] = Map([])
      let fans = context.members(inventory, fan => fan.resource)
      for fan in fans {
        let health = reported_health(fan.status)
        if fan.resource is Some(source) {
          health_by_uri[source.uri] = health
        }
        let speed = reported_reading(fan.speed_percent)
        println(
          "  Fan \{reported(fan.id)} speed_percent=\{speed} health=\{health}",
        )
      }
      print_redundancy_groups(
        "Fan",
        thermal.fan_redundancy(),
        health_by_uri,
        inventory.failures,
      )
      for fan in fans {
        let id = reported(fan.id)
        print_component_assembly("Fan \{id} assembly", "  ", async fn() {
          fan.assembly(client)
        })
      }
      for
        filter in context.members(client.list_filters(thermal), filter => {
          Some(filter.resource)
        }) {
        println(
          "  Filter \{filter.resource.uri} model=\{reported(filter.model)} service_hours=\{reported(filter.service_hours)} rated_hours=\{reported(filter.rated_service_hours)} pressure_delta_kPa=\{reported_reading(filter.delta_liquid_pressure_kpa)} health=\{reported_health(filter.status)}",
        )
      }
      for
        pump in context.members(client.list_pumps(thermal), pump => {
          Some(pump.resource)
        }) {
        let rpm = reported(pump.speed_rpm()) catch { _ => "malformed" }
        println(
          "  Pump \{pump.resource.uri} type=\{reported(pump.pump_type)} speed_percent=\{reported_reading(pump.speed_percent)} speed_rpm=\{rpm} inlet_pressure_kPa=\{reported_reading(pump.inlet_pressure_kpa)} health=\{reported_health(pump.status)}",
        )
      }
      for
        heater in context.members(client.list_heaters(thermal), heater => {
          Some(heater.resource)
        }) {
        println(
          "  Heater \{heater.resource.uri} model=\{reported(heater.model)} part_number=\{reported(heater.part_number)} context=\{reported(heater.physical_context)} health=\{reported_health(heater.status)}",
        )
        try heater.metrics(client) catch {
          error => println("    Heater metrics " + inventory_error(error))
        } noraise {
          Value(metrics) => {
            context.record(metrics.resource.uri, "read")
            println("    Heater metrics " + metrics.resource.uri)
            println(
              "      pre_power_on_s=\{reported(metrics.pre_power_on_seconds)} runtime_s=\{reported(metrics.runtime_seconds)} power_W=\{reported_reading(metrics.power_watts)} reported_temperature_count=\{reported(metrics.temperature_readings_count)}",
            )
          }
          Missing | Null => ()
        }
      }
      for
        connector in context.members(client.list_coolant_connectors(thermal), connector => {
          Some(connector.resource)
        }) {
        println(
          "  Coolant connector \{connector.resource.uri} type=\{reported(connector.connector_type)} loop=\{reported(connector.cooling_loop_name)} health=\{reported_health(connector.status)}",
        )
        println(
          "    flow_L_per_min=\{reported_reading(connector.flow_liters_per_minute)} delta_C=\{reported_reading(connector.delta_temperature_celsius)} delta_kPa=\{reported_reading(connector.delta_pressure_kpa)} removed_kW=\{reported_reading(connector.heat_removed_kw)} valve_position_percent=\{reported_reading(connector.valve_position_percent)}",
        )
      }
    }
    for
      sensor in context.members(chassis.sensors(client), sensor => {
        Some(sensor.resource)
      }) {
      println(
        "  \{reported(sensor.reading_type)} \{reported(sensor.reading)} \{reported(sensor.reading_units)} uri=\{sensor.resource.uri}",
      )
    }
  }
  let logs : Array[
    (String, @moonredfish.TypedCollection[@moonredfish.LogEntry]),
  ] = []
  let by_uri : Map[String, @moonredfish.LogEntry] = Map([])
  let unreadable : Map[String, Error] = Map([])
  for chassis in chassis_items {
    for service in readable(client.list_log_services(chassis.resource)) {
      let entries = service.entries(client)
      logs.push((service.resource.uri, entries))
      for entry in entries.items.value().unwrap_or([]) {
        by_uri[entry.resource.uri] = entry
      }
      for uri, error in entries.failures {
        unreadable[uri] = error
      }
    }
  }
  for (service_uri, entries) in logs {
    println("Historical log " + service_uri)
    for entry in readable(entries) {
      println("    entry " + entry.resource.uri)
      println(
        "    created=\{reported(entry.created)} severity=\{reported(entry.severity)} \{reported(entry.message)}",
      )
      print_origin(entry, components)
      print_history(entry, by_uri, unreadable)
    }
  }
}
