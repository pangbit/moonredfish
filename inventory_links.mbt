///|
/// Legacy chassis Thermal arrays. Missing/null arrays differ from empty arrays.
pub struct Thermal {
  resource : Resource
  temperatures : Field[Array[Temperature]]
  fans : Field[Array[Fan]]
}

///|
/// Legacy chassis Power arrays, without inventing aggregate health or totals.
pub struct Power {
  resource : Resource
  power_supplies : Field[Array[PowerSupply]]
  power_control : Field[Array[PowerControl]]
}

///|
pub fn Resource::thermal(self : Resource) -> Thermal raise RedfishError {
  {
    resource: self,
    temperatures: read_array(self.json, "Temperatures", parse_temperature),
    fans: read_array(self.json, "Fans", fan => {
      parse_fan(fan, whole_number_value)
    }),
  }
}

///|
pub fn Resource::power(self : Resource) -> Power raise RedfishError {
  {
    resource: self,
    power_supplies: read_array(self.json, "PowerSupplies", parse_powersupply),
    power_control: read_array(self.json, "PowerControl", parse_powercontrol),
  }
}

///|
pub fn Resource::fan(self : Resource) -> Fan raise RedfishError {
  let fan = parse_fan(self.json, number_value)
  { ..fan, resource: Some(self), }
}

///|
/// Reported group identity, member URIs and group status.
pub struct RedundantGroup {
  group_name : Field[String]
  member_links : Field[Array[String]]
  status : Field[Health]
}

///|
fn parse_redundant_group(group : Json) -> RedundantGroup raise RedfishError {
  {
    group_name: read_field(group, "GroupName", string_value),
    member_links: read_array(group, "RedundancyGroup", link_uri),
    status: read_field(group, "Status", parse_health),
  }
}

///|
/// The chassis thermal subsystem's own status and its declared coolant connector groups.
pub struct ThermalSubsystem {
  resource : Resource
  status : Field[Health]
  coolant_connector_redundancy : Field[Array[RedundantGroup]]
}

///|
/// Decodes an already-read subsystem and leaves its connector member links unresolved.
pub fn Resource::thermal_subsystem(
  self : Resource,
) -> ThermalSubsystem raise RedfishError {
  {
    resource: self,
    status: read_field(self.json, "Status", parse_health),
    coolant_connector_redundancy: read_array(
      self.json,
      "CoolantConnectorRedundancy",
      parse_redundant_group,
    ),
  }
}

///|
/// Reads the full-speed override setting reported by this subsystem.
pub fn ThermalSubsystem::fans_full_speed_override_enable(
  self : ThermalSubsystem,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "FansFullSpeedOverrideEnable", bool_value)
}

///|
/// Reads the embedded groups in ThermalSubsystem.FanRedundancy without fetching members.
pub fn Resource::fan_redundancy(
  self : Resource,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  read_array(self.json, "FanRedundancy", parse_redundant_group)
}

///|
/// Reads the embedded groups in PowerSubsystem.PowerSupplyRedundancy without fetching members.
pub fn Resource::power_supply_redundancy(
  self : Resource,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  read_array(self.json, "PowerSupplyRedundancy", parse_redundant_group)
}

///|
pub fn Resource::power_supply(
  self : Resource,
) -> PowerSupply raise RedfishError {
  let supply = parse_powersupply(self.json)
  { ..supply, resource: Some(self), }
}

///|
/// Fetches a linked collection within one shared body/member/page/time budget.
/// Missing/null links are not errors; advertised links returning 403/404 are errors.
async fn Client::linked_members(
  self : Client,
  owner : Resource,
  key : String,
) -> Field[Array[Resource]] {
  match read_field(owner.json, key, link_uri) {
    Missing => Missing
    Null => Null
    Value(path) => {
      let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
      Value(
        @async.with_timeout(
          self.operation_timeout_ms,
          async fn() {
            let result = []
            for uri in self.read_members(path, budget) {
              result.push(self.read_resource(uri, budget~))
            }
            result
          },
          error=OperationTimeout,
        ),
      )
    }
  }
}

///|
async fn Client::linked_resource(
  self : Client,
  owner : Resource,
  key : String,
) -> Field[Resource] {
  match read_field(owner.json, key, link_uri) {
    Missing => Missing
    Null => Null
    Value(path) => {
      let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
      Value(
        @async.with_timeout(
          self.operation_timeout_ms,
          async fn() { self.read_resource(path, budget~) },
          error=OperationTimeout,
        ),
      )
    }
  }
}

///|
async fn[T] Client::linked_inventory_singleton(
  self : Client,
  owner : Resource,
  key : String,
  decode : (Resource) -> T raise RedfishError,
) -> Field[T] {
  match read_field(owner.json, key, object_value) {
    Missing => Missing
    Null => Null
    Value(raw) => {
      // Require a validated Redfish URI, including when an inline resource is used.
      ignore(link_uri(raw))
      self.resolve_or_get(
        resolved_link_with_state(raw, owner.consumed_singletons, key),
        decode,
      )
    }
  }
}

///|
/// Reads the Systems collection advertised by a previously fetched service root.
/// Items follow service order. Failed members are keyed by their declared URI.
/// A missing or null Systems link yields an empty result.
pub async fn Client::list_systems(
  self : Client,
  root : Resource,
) -> TypedCollection[SystemInfo] {
  let path = root.link("Systems").unwrap_or("")
  self.get_collection_objects(path, Resource::system_info)
}

///|
/// Returns the physical chassis URIs declared in ComputerSystem.Links.Chassis.
pub fn SystemInfo::chassis_links(
  self : SystemInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Chassis", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the Chassis collection advertised by the service root. Readable chassis
/// stay in service order, with errors keyed by URI. An absent or null link
/// yields an empty result.
pub async fn Client::list_chassis(
  self : Client,
  root : Resource,
) -> TypedCollection[ChassisInfo] {
  let path = root.link("Chassis").unwrap_or("")
  self.get_collection_objects(path, Resource::chassis_info)
}

///|
/// Follows ComputerSystem.Processors. Does not guess a conventional URI.
pub async fn Client::processors(
  self : Client,
  system : Resource,
) -> Field[Array[Processor]] {
  match self.linked_members(system, "Processors") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::processor))
  }
}

///|
/// Lists readable processors in service order and reports failures by URI.
pub async fn SystemInfo::processors(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[Processor] {
  let path = self.resource.link("Processors").unwrap_or("")
  client.get_collection_objects(path, Resource::processor)
}

///|
/// Returns this DIMM's Links.Processors declarations in array order.
pub fn Memory::processor_uris(
  self : Memory,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Processors", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads the processors declared by this DIMM and retains failures by URI.
pub async fn Memory::processors(
  self : Memory,
  client : Client,
) -> TypedCollection[Processor] {
  client.get_objects(
    self.processor_uris().value().unwrap_or([]),
    Resource::processor,
  )
}

///|
/// Follows ComputerSystem.Memory; incomplete collections are never returned.
pub async fn Client::memory(
  self : Client,
  system : Resource,
) -> Field[Array[Memory]] {
  match self.linked_members(system, "Memory") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::memory))
  }
}

///|
/// Lists readable DIMMs in service order and reports member failures by URI.
pub async fn SystemInfo::memory(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[Memory] {
  let path = self.resource.link("Memory").unwrap_or("")
  client.get_collection_objects(path, Resource::memory)
}

///|
/// Same typed DIMM result as `memory`, plus the first failed collection page
/// when known. No additional collection or member requests are made.
pub async fn SystemInfo::memory_with_page_diagnostic(
  self : SystemInfo,
  client : Client,
) -> (TypedCollection[Memory], CollectionPageDiagnostic?) {
  let path = self.resource.link("Memory").unwrap_or("")
  client.get_collection_objects_with_page_diagnostic(path, Resource::memory)
}

///|
/// Follows the legacy Chassis.Thermal link; no fallback to newer resources.
pub async fn Client::thermal(
  self : Client,
  chassis : Resource,
) -> Field[Thermal] {
  match self.linked_resource(chassis, "Thermal") {
    Missing => Missing
    Null => Null
    Value(resource) => Value(resource.thermal())
  }
}

///|
/// Follows the legacy Chassis.Power link; no fallback to newer resources.
pub async fn Client::power(self : Client, chassis : Resource) -> Field[Power] {
  match self.linked_resource(chassis, "Power") {
    Missing => Missing
    Null => Null
    Value(resource) => Value(resource.power())
  }
}

///|
/// Follows a Chassis Sensors collection. Units and ReadingType are preserved.
pub async fn Client::sensors(
  self : Client,
  owner : Resource,
) -> Field[Array[Sensor]] {
  match self.linked_members(owner, "Sensors") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::sensor))
  }
}

///|
/// Reads the chassis sensor collection in service order, retaining per-URI errors.
pub async fn ChassisInfo::sensors(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[Sensor] {
  let path = self.resource.link("Sensors").unwrap_or("")
  client.get_collection_objects(path, Resource::sensor)
}

///|
/// Reads the modern thermal subsystem advertised by a chassis.
pub async fn Client::thermal_subsystem(
  self : Client,
  chassis : Resource,
) -> Field[Resource] {
  self.linked_resource(chassis, "ThermalSubsystem")
}

///|
/// Reads the modern power subsystem advertised by a chassis.
pub async fn Client::power_subsystem(
  self : Client,
  chassis : Resource,
) -> Field[Resource] {
  self.linked_resource(chassis, "PowerSubsystem")
}

///|
/// Follows ThermalSubsystem.Fans. Modern SpeedPercent is separate from legacy Reading.
pub async fn Client::fans(
  self : Client,
  subsystem : Resource,
) -> Field[Array[Fan]] {
  match self.linked_members(subsystem, "Fans") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::fan))
  }
}

///|
/// Lists readable fans in service order, with failures keyed by URI.
pub async fn Client::list_fans(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[Fan] {
  let path = subsystem.link("Fans").unwrap_or("")
  self.get_collection_objects(path, Resource::fan)
}

///|
/// Follows PowerSubsystem.PowerSupplies. Metrics links remain in the raw JSON.
pub async fn Client::power_supplies(
  self : Client,
  subsystem : Resource,
) -> Field[Array[PowerSupply]] {
  match self.linked_members(subsystem, "PowerSupplies") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::power_supply))
  }
}

///|
/// Lists readable supplies in service order, with failures keyed by URI.
pub async fn Client::list_power_supplies(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[PowerSupply] {
  let path = subsystem.link("PowerSupplies").unwrap_or("")
  self.get_collection_objects(path, Resource::power_supply)
}

///|
/// Validated link arrays share member/byte/time limits and first-occurrence order.
async fn[T] Client::read_link_array(
  self : Client,
  paths : Field[Array[String]],
  decode : (Resource) -> T raise RedfishError,
) -> Field[Array[T]] {
  match paths {
    Missing => Missing
    Null => Null
    Value(paths) => {
      let seen : Map[String, Bool] = Map([])
      let unique = []
      for path in paths {
        if !seen.contains(path) {
          if unique.length() >= self.max_members {
            raise MemberLimit
          }
          seen[path] = true
          unique.push(path)
        }
      }
      let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
      Value(
        @async.with_timeout(
          self.operation_timeout_ms,
          async fn() {
            let result = []
            for path in unique {
              result.push(decode(self.read_resource(path, budget~)))
            }
            result
          },
          error=OperationTimeout,
        ),
      )
    }
  }
}
