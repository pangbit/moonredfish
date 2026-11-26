///|
/// A schema property distinguishes absence, explicit JSON null and a real value.
/// Unknown enum strings are retained. No measurement is replaced with zero.
pub enum Field[T] {
  Missing
  Null
  Value(T)
}

///|
/// Explicitly collapse unavailable values when the application does not need the distinction.
pub fn[T] Field::value(self : Field[T]) -> T? {
  match self {
    Value(value) => Some(value)
    Missing | Null => None
  }
}

///|
/// Reported status only; unknown strings are not classified as healthy.
pub struct Health {
  json : Json
  state : Field[String]
  health : Field[String]
  health_rollup : Field[String]
}

///|
/// Common ComputerSystem inventory fields. The original resource is retained.
pub struct SystemInfo {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  uuid : Field[String]
  part_number : Field[String]
  asset_tag : Field[String]
  hostname : Field[String]
  bios_version : Field[String]
  power_state : Field[String]
  status : Field[Health]
  processor_count : Field[Int32]
  logical_processor_count : Field[UInt64]
  total_memory_gib : Field[Double]
  total_persistent_memory_gib : Field[Double]
}

///|
/// Common Chassis inventory fields. No identifiers are redacted in memory.
pub struct ChassisInfo {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  uuid : Field[String]
  part_number : Field[String]
  asset_tag : Field[String]
  chassis_type : Field[String]
  power_state : Field[String]
  status : Field[Health]
}

///|
/// Identifiers in the selected chassis's Oem.Supermicro object.
pub struct SupermicroChassisIdentifiers {
  board_id : Field[String]
  board_serial_number : Field[String]
  guid : Field[String]
}

///|
/// Read the Supermicro extension from the saved chassis JSON.
pub fn ChassisInfo::supermicro_identifiers(
  self : ChassisInfo,
) -> Field[SupermicroChassisIdentifiers] raise RedfishError {
  nested_field(self.resource.json, "Oem", "Supermicro", object => {
    {
      board_id: read_field(object, "BoardID", string_value),
      board_serial_number: read_field(object, "BoardSerialNumber", string_value),
      guid: read_field(object, "GUID", string_value),
    }
  })
}

///|
/// Physical specifications reported by a chassis. HeightRackUnits uses the chassis's RackUnits convention.
pub struct ChassisDimensions {
  height_mm : Field[Double]
  width_mm : Field[Double]
  depth_mm : Field[Double]
  weight_kg : Field[Double]
  height_rack_units : Field[Double]
}

///|
/// Reported bounds on total chassis power consumption and the parent supply flag.
pub struct ChassisPowerProfile {
  min_power_watts : Field[Double]
  max_power_watts : Field[Double]
  powered_by_parent : Field[Bool]
}

///|
/// Mounting space and unit conventions reported by the chassis.
pub struct ChassisRackMount {
  capacity_units : Field[Double]
  depth_mm : Field[Double]
  width_type : Field[String]
  rack_units : Field[String]
}

///|
/// Thermal characteristics declared on the selected chassis.
pub struct ChassisThermalProfile {
  environmental_class : Field[String]
  thermal_direction : Field[String]
  thermal_managed_by_parent : Field[Bool]
}

///|
/// Common Manager inventory fields, including BMC firmware when reported.
pub struct ManagerInfo {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  uuid : Field[String]
  manager_type : Field[String]
  firmware_version : Field[String]
  power_state : Field[String]
  status : Field[Health]
}

///|
/// Common Processor inventory. Counts remain distinct from unknown values.
pub struct Processor {
  resource : Resource
  socket : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  processor_type : Field[String]
  instruction_set : Field[String]
  architecture : Field[String]
  total_cores : Field[Int32]
  total_enabled_cores : Field[Int64]
  total_threads : Field[Int32]
  max_speed_mhz : Field[Double]
  status : Field[Health]
}

///|
/// Capacity is reported in MiB. OperatingSpeedMhz uses MT/s for DDR and MHz
/// for devices that transfer at the bus clock rate.
pub struct Memory {
  resource : Resource
  manufacturer : Field[String]
  serial_number : Field[String]
  part_number : Field[String]
  device_locator : Field[String]
  memory_device_type : Field[String]
  capacity_mib : Field[Double]
  operating_speed_mhz : Field[Double]
  status : Field[Health]
}

///|
/// One legacy Thermal temperature; signed/fractional Celsius is preserved.
pub struct Temperature {
  json : Json
  member_id : Field[String]
  name : Field[String]
  reading_celsius : Field[Double]
  upper_threshold_non_critical : Field[Double]
  upper_threshold_critical : Field[Double]
  status : Field[Health]
}

///|
/// A modern sensor excerpt; null Reading is not zero.
pub struct SensorReading {
  json : Json
  reading : Field[Double]
}

///|
/// A legacy embedded fan or modern Fan resource. Units are not guessed.
pub struct Fan {
  json : Json
  resource : Resource?
  uri : Field[String]
  id : Field[String]
  member_id : Field[String]
  name : Field[String]
  reading : Field[Double]
  reading_units : Field[String]
  speed_percent : Field[SensorReading]
  status : Field[Health]
}

///|
/// A rotor speed excerpt with a percentage reading and an independent RPM reading.
pub struct SensorFanExcerpt {
  sensor : SensorReading
  speed_rpm : Field[Double]
}

///|
/// Asset strings belong to the standalone Fan resource that supplied them.
fn Fan::asset_string(self : Fan, key : String) -> Field[String] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, key, string_value)
}

///|
pub fn Fan::manufacturer(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("Manufacturer")
}

///|
pub fn Fan::model(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("Model")
}

///|
pub fn Fan::part_number(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("PartNumber")
}

///|
pub fn Fan::spare_part_number(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("SparePartNumber")
}

///|
pub fn Fan::serial_number(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("SerialNumber")
}

///|
/// Locator state reported by a standalone Fan resource.
pub fn Fan::location_indicator_active(self : Fan) -> Field[Bool] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "LocationIndicatorActive", bool_value)
}

///|
/// Diameter of the standalone fan assembly, in millimeters.
pub fn Fan::diameter_mm(self : Fan) -> Field[UInt64] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "FanDiameterMm", model_unsigned)
}

///|
/// Reported affected device or region within the chassis.
pub fn Fan::physical_context(self : Fan) -> Field[String] raise RedfishError {
  self.asset_string("PhysicalContext")
}

///|
/// Whether vendor policy permits independent replacement of this component.
pub fn Fan::replaceable(self : Fan) -> Field[Bool] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "Replaceable", bool_value)
}

///|
/// Hot-plug capability reported by the standalone fan.
pub fn Fan::hot_pluggable(self : Fan) -> Field[Bool] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "HotPluggable", bool_value)
}

///|
pub fn Fan::rated_speed_rpm(self : Fan) -> Field[Int64] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "RatedSpeedRPM", model_integer)
}

///|
pub fn Fan::rated_secondary_speed_rpm(self : Fan) -> Field[Int64] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "RatedSecondarySpeedRPM", model_integer)
}

///|
pub fn Fan::secondary_speed_percent(self : Fan) -> Field[SensorFanExcerpt] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "SecondarySpeedPercent", value => {
    { sensor: parse_sensorreading(value), speed_rpm: read_field(value, "SpeedRPM", number_value) }
  })
}

///|
/// Total power excerpt on the standalone Fan resource.
pub fn Fan::power_watts(self : Fan) -> Field[SensorPowerExcerpt] raise RedfishError {
  guard self.resource is Some(fan) else { return Missing }
  read_field(fan.json, "PowerWatts", parse_power_sensor_excerpt)
}

///|
/// Legacy embedded supply or modern PowerSupply resource.
pub struct PowerSupply {
  json : Json
  resource : Resource?
  uri : Field[String]
  id : Field[String]
  member_id : Field[String]
  name : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  serial_number : Field[String]
  part_number : Field[String]
  spare_part_number : Field[String]
  firmware_version : Field[String]
  hot_pluggable : Field[Bool]
  power_supply_type : Field[String]
  line_input_voltage_type : Field[String]
  input_nominal_voltage_type : Field[String]
  line_input_voltage : Field[Double]
  power_capacity_watts : Field[Double]
  last_power_output_watts : Field[Double]
  status : Field[Health]
}

///|
/// Vendor-reported hardware revision (Version) on a standalone power supply.
pub fn PowerSupply::hardware_version(self : PowerSupply) -> Field[String] raise RedfishError {
  guard self.resource is Some(supply) else { return Missing }
  read_field(supply.json, "Version", string_value)
}

///|
/// Reported condition of the standalone supply's input line.
pub fn PowerSupply::line_input_status(self : PowerSupply) -> Field[String] raise RedfishError {
  guard self.resource is Some(supply) else { return Missing }
  read_field(supply.json, "LineInputStatus", string_value)
}

///|
/// Reported nominal output category for a single-line infrastructure supply.
pub fn PowerSupply::output_nominal_voltage_type(
  self : PowerSupply,
) -> Field[String] raise RedfishError {
  guard self.resource is Some(supply) else { return Missing }
  read_field(supply.json, "OutputNominalVoltageType", string_value)
}

///|
fn PowerSupply::embedded_count(self : PowerSupply, key : String) -> Field[Int64] raise RedfishError {
  guard self.resource is None else { return Missing }
  read_field(self.json, key, value => {
    if value is Number(_, repr=None) {
      return safe_integer_value(value).to_int64()
    }
    let count = model_integer(value)
    guard count >= 0L else { raise InvalidResponse("expected nonnegative power supply count") }
    count
  })
}

///|
/// The RelatedItem count annotation on the saved Power.PowerSupplies member.
pub fn PowerSupply::related_item_count(self : PowerSupply) -> Field[Int64] raise RedfishError {
  self.embedded_count("RelatedItem@odata.count")
}

///|
/// The Redundancy count annotation on the saved Power.PowerSupplies member.
pub fn PowerSupply::redundancy_count(self : PowerSupply) -> Field[Int64] raise RedfishError {
  self.embedded_count("Redundancy@odata.count")
}

///|
fn PowerSupply::embedded_measurement(
  self : PowerSupply,
  key : String,
) -> Field[Double] raise RedfishError {
  guard self.resource is None else { return Missing }
  read_field(self.json, key, number_value)
}

///|
/// Measured input power in watts on an embedded Power.PowerSupplies member.
pub fn PowerSupply::power_input_watts(
  self : PowerSupply,
) -> Field[Double] raise RedfishError {
  self.embedded_measurement("PowerInputWatts")
}

///|
/// Measured output power in watts on an embedded Power.PowerSupplies member.
pub fn PowerSupply::power_output_watts(
  self : PowerSupply,
) -> Field[Double] raise RedfishError {
  self.embedded_measurement("PowerOutputWatts")
}

///|
/// The efficiency percentage reported by an embedded Power.PowerSupplies member.
pub fn PowerSupply::efficiency_percent(
  self : PowerSupply,
) -> Field[Double] raise RedfishError {
  self.embedded_measurement("EfficiencyPercent")
}

///|
/// Reported load and rated efficiency percentages at one standalone supply rating point.
pub struct PowerSupplyEfficiencyRating {
  load_percent : Field[Double]
  efficiency_percent : Field[Double]
}

///|
/// Reads the standalone supply's declared rating points in their original order.
pub fn PowerSupply::efficiency_ratings(
  self : PowerSupply,
) -> Field[Array[Field[PowerSupplyEfficiencyRating]]] raise RedfishError {
  guard self.resource is Some(_) else { return Missing }
  read_nullable_items(self.json, "EfficiencyRatings", row => {
    load_percent: read_field(row, "LoadPercent", number_value),
    efficiency_percent: read_field(row, "EfficiencyPercent", number_value),
  })
}

///|
/// One legacy PowerControl entry. Values are reported watts, not derived.
pub struct PowerControl {
  json : Json
  member_id : Field[String]
  name : Field[String]
  power_consumed_watts : Field[Double]
  power_capacity_watts : Field[Double]
  status : Field[Health]
}

///|
/// A modern Sensor reading, with reported type and units retained as strings.
pub struct Sensor {
  resource : Resource
  reading : Field[Double]
  reading_units : Field[String]
  reading_type : Field[String]
  status : Field[Health]
}

///|
fn parse_health(value : Json) -> Health raise RedfishError {
  require_object(value)
  {
    json: value,
    state: read_field(value, "State", string_value),
    health: read_field(value, "Health", string_value),
    health_rollup: read_field(value, "HealthRollup", string_value),
  }
}

///|
pub fn Resource::system_info(self : Resource) -> SystemInfo raise RedfishError {
  let value = self.json
  {
    resource: self,
    manufacturer: read_field(value, "Manufacturer", string_value),
    model: read_field(value, "Model", string_value),
    serial_number: read_field(value, "SerialNumber", string_value),
    uuid: read_field(value, "UUID", string_value),
    part_number: read_field(value, "PartNumber", string_value),
    asset_tag: read_field(value, "AssetTag", string_value),
    hostname: read_field(value, "HostName", string_value),
    bios_version: read_field(value, "BiosVersion", string_value),
    power_state: read_field(value, "PowerState", string_value),
    status: read_field(value, "Status", parse_health),
    processor_count: nested_field(
      value, "ProcessorSummary", "Count", count_value,
    ),
    logical_processor_count: model_optional(
      nested_field(
        value, "ProcessorSummary", "LogicalProcessorCount", model_unsigned,
      ),
    ),
    total_memory_gib: nested_field(
      value, "MemorySummary", "TotalSystemMemoryGiB", number_value,
    ),
    total_persistent_memory_gib: model_optional(
      nested_field(
        value, "MemorySummary", "TotalSystemPersistentMemoryGiB", number_value,
      ),
    ),
  }
}

///|
pub fn Resource::chassis_info(
  self : Resource,
) -> ChassisInfo raise RedfishError {
  let value = self.json
  {
    resource: self,
    manufacturer: read_field(value, "Manufacturer", string_value),
    model: read_field(value, "Model", string_value),
    serial_number: read_field(value, "SerialNumber", string_value),
    uuid: read_field(value, "UUID", string_value),
    part_number: read_field(value, "PartNumber", string_value),
    asset_tag: read_field(value, "AssetTag", string_value),
    chassis_type: read_field(value, "ChassisType", string_value),
    power_state: read_field(value, "PowerState", string_value),
    status: read_field(value, "Status", parse_health),
  }
}

///|
pub fn ChassisInfo::sku(self : ChassisInfo) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
pub fn ChassisInfo::spare_part_number(
  self : ChassisInfo,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SparePartNumber", string_value)
}

///|
/// The vendor's hardware revision reported in the chassis Version field.
pub fn ChassisInfo::hardware_version(
  self : ChassisInfo,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Version", string_value)
}

///|
/// Locator state reported by this chassis.
pub fn ChassisInfo::location_indicator_active(self : ChassisInfo) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LocationIndicatorActive", bool_value)
}

///|
/// Original IndicatorLED text, deprecated in Chassis v1.14.0.
pub fn ChassisInfo::indicator_led(self : ChassisInfo) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "IndicatorLED", string_value)
}

///|
/// Independent replacement under the vendor's policy, as reported by this chassis.
pub fn ChassisInfo::replaceable(self : ChassisInfo) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Replaceable", bool_value)
}

///|
/// Hot-plug capability reported by this chassis.
pub fn ChassisInfo::hot_pluggable(self : ChassisInfo) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "HotPluggable", bool_value)
}

///|
/// Readiness flag captured in this chassis's saved report.
pub fn ChassisInfo::ready_to_remove(self : ChassisInfo) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "ReadyToRemove", bool_value)
}

///|
/// Names of external electrical sources reported by this chassis.
pub fn ChassisInfo::electrical_source_names(
  self : ChassisInfo,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "ElectricalSourceNames", nullable_string_value)
}

///|
/// Names of external heating or cooling equipment reported by this chassis.
pub fn ChassisInfo::heating_cooling_equipment_names(
  self : ChassisInfo,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "HeatingCoolingEquipmentNames", nullable_string_value)
}

///|
/// Reads the selected chassis's own published dimensions and mass.
pub fn ChassisInfo::dimensions(self : ChassisInfo) -> ChassisDimensions raise RedfishError {
  let json = self.resource.json
  {
    height_mm: read_field(json, "HeightMm", number_value),
    width_mm: read_field(json, "WidthMm", number_value),
    depth_mm: read_field(json, "DepthMm", number_value),
    weight_kg: read_field(json, "WeightKg", number_value),
    height_rack_units: read_field(json, "HeightRackUnits", number_value),
  }
}

///|
/// Reads the saved power specifications on this chassis.
pub fn ChassisInfo::power_profile(self : ChassisInfo) -> ChassisPowerProfile raise RedfishError {
  let json = self.resource.json
  {
    min_power_watts: read_field(json, "MinPowerWatts", number_value),
    max_power_watts: read_field(json, "MaxPowerWatts", number_value),
    powered_by_parent: read_field(json, "PoweredByParent", bool_value),
  }
}

///|
/// Reads the saved mounting specifications. RackMountCapacityUnits is defined for Rack chassis.
pub fn ChassisInfo::rack_mount(self : ChassisInfo) -> ChassisRackMount raise RedfishError {
  let json = self.resource.json
  {
    capacity_units: read_field(json, "RackMountCapacityUnits", number_value),
    depth_mm: read_field(json, "RackMountDepthMm", number_value),
    width_type: read_field(json, "RackMountWidth", string_value),
    rack_units: read_field(json, "RackUnits", string_value),
  }
}

///|
/// Reads the saved ASHRAE class, thermal path direction and parent-management flag.
pub fn ChassisInfo::thermal_profile(self : ChassisInfo) -> ChassisThermalProfile raise RedfishError {
  let json = self.resource.json
  {
    environmental_class: read_field(json, "EnvironmentalClass", string_value),
    thermal_direction: read_field(json, "ThermalDirection", string_value),
    thermal_managed_by_parent: read_field(json, "ThermalManagedByParent", bool_value),
  }
}

///|
pub fn Resource::manager_info(
  self : Resource,
) -> ManagerInfo raise RedfishError {
  let value = self.json
  {
    resource: self,
    manufacturer: read_field(value, "Manufacturer", string_value),
    model: read_field(value, "Model", string_value),
    serial_number: read_field(value, "SerialNumber", string_value),
    uuid: read_field(value, "UUID", string_value),
    manager_type: read_field(value, "ManagerType", string_value),
    firmware_version: read_field(value, "FirmwareVersion", string_value),
    power_state: read_field(value, "PowerState", string_value),
    status: read_field(value, "Status", parse_health),
  }
}

///|
pub fn Resource::processor(self : Resource) -> Processor raise RedfishError {
  let value = self.json
  {
    resource: self,
    socket: read_field(value, "Socket", string_value),
    manufacturer: read_field(value, "Manufacturer", string_value),
    model: read_field(value, "Model", string_value),
    processor_type: read_field(value, "ProcessorType", string_value),
    instruction_set: read_field(value, "InstructionSet", string_value),
    architecture: read_field(value, "ProcessorArchitecture", string_value),
    total_cores: read_field(value, "TotalCores", count_value),
    total_enabled_cores: model_optional(
      read_field(value, "TotalEnabledCores", model_integer),
    ),
    total_threads: read_field(value, "TotalThreads", count_value),
    max_speed_mhz: read_field(value, "MaxSpeedMHz", whole_number_value),
    status: read_field(value, "Status", parse_health),
  }
}

///|
pub fn Resource::memory(self : Resource) -> Memory raise RedfishError {
  let value = self.json
  {
    resource: self,
    manufacturer: read_field(value, "Manufacturer", string_value),
    serial_number: read_field(value, "SerialNumber", string_value),
    part_number: read_field(value, "PartNumber", string_value),
    device_locator: read_field(value, "DeviceLocator", string_value),
    memory_device_type: read_field(value, "MemoryDeviceType", string_value),
    capacity_mib: read_field(value, "CapacityMiB", whole_number_value),
    operating_speed_mhz: read_field(
      value, "OperatingSpeedMhz", whole_number_value,
    ),
    status: read_field(value, "Status", parse_health),
  }
}

///|
/// Reads the number of ranks reported by this DIMM.
pub fn Memory::rank_count(self : Memory) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RankCount", model_integer)
}

///|
/// Reads the DIMM's reported data width in bits.
pub fn Memory::data_width_bits(
  self : Memory,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "DataWidthBits", model_integer)
}

///|
/// Reads the DIMM's reported bus width in bits.
pub fn Memory::bus_width_bits(self : Memory) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "BusWidthBits", model_integer)
}

///|
fn parse_temperature(value : Json) -> Temperature raise RedfishError {
  require_object(value)
  {
    json: value,
    member_id: read_field(value, "MemberId", string_value),
    name: read_field(value, "Name", string_value),
    reading_celsius: read_field(value, "ReadingCelsius", number_value),
    upper_threshold_non_critical: read_field(
      value, "UpperThresholdNonCritical", number_value,
    ),
    upper_threshold_critical: read_field(
      value, "UpperThresholdCritical", number_value,
    ),
    status: read_field(value, "Status", parse_health),
  }
}

///|
fn parse_sensorreading(value : Json) -> SensorReading raise RedfishError {
  require_object(value)
  { json: value, reading: read_field(value, "Reading", number_value), }
}

///|
fn parse_fan(
  value : Json,
  decode_reading : (Json) -> Double raise RedfishError,
) -> Fan raise RedfishError {
  require_object(value)
  {
    json: value,
    resource: None,
    uri: read_field(value, "@odata.id", string_value),
    id: read_field(value, "Id", string_value),
    member_id: read_field(value, "MemberId", string_value),
    name: read_field(value, "Name", string_value),
    reading: read_field(value, "Reading", decode_reading),
    reading_units: read_field(value, "ReadingUnits", string_value),
    speed_percent: read_field(value, "SpeedPercent", parse_sensorreading),
    status: read_field(value, "Status", parse_health),
  }
}

///|
fn parse_powersupply(
  value : Json,
  resource : Resource?,
) -> PowerSupply raise RedfishError {
  require_object(value)
  let (supported_line, detected_nominal) = match resource {
    None => (read_field(value, "LineInputVoltageType", string_value), Missing)
    Some(_) => (Missing, read_field(value, "InputNominalVoltageType", string_value))
  }
  {
    json: value,
    resource,
    uri: read_field(value, "@odata.id", string_value),
    id: read_field(value, "Id", string_value),
    member_id: read_field(value, "MemberId", string_value),
    name: read_field(value, "Name", string_value),
    manufacturer: read_field(value, "Manufacturer", string_value),
    model: read_field(value, "Model", string_value),
    serial_number: read_field(value, "SerialNumber", string_value),
    part_number: read_field(value, "PartNumber", string_value),
    spare_part_number: read_field(value, "SparePartNumber", string_value),
    firmware_version: read_field(value, "FirmwareVersion", string_value),
    hot_pluggable: read_field(value, "HotPluggable", bool_value),
    power_supply_type: read_field(value, "PowerSupplyType", string_value),
    line_input_voltage_type: supported_line,
    input_nominal_voltage_type: detected_nominal,
    line_input_voltage: read_field(value, "LineInputVoltage", number_value),
    power_capacity_watts: read_field(value, "PowerCapacityWatts", number_value),
    last_power_output_watts: read_field(
      value, "LastPowerOutputWatts", number_value,
    ),
    status: read_field(value, "Status", parse_health),
  }
}

///|
fn parse_powercontrol(value : Json) -> PowerControl raise RedfishError {
  require_object(value)
  {
    json: value,
    member_id: read_field(value, "MemberId", string_value),
    name: read_field(value, "Name", string_value),
    power_consumed_watts: read_field(value, "PowerConsumedWatts", number_value),
    power_capacity_watts: read_field(value, "PowerCapacityWatts", number_value),
    status: read_field(value, "Status", parse_health),
  }
}

///|
pub fn Resource::sensor(self : Resource) -> Sensor raise RedfishError {
  let value = self.json
  {
    resource: self,
    reading: read_field(value, "Reading", number_value),
    reading_units: read_field(value, "ReadingUnits", string_value),
    reading_type: read_field(value, "ReadingType", string_value),
    status: read_field(value, "Status", parse_health),
  }
}

///|
/// Input group declared by this sensor. Member links remain unresolved.
pub fn Sensor::sensor_group(self : Sensor) -> Field[RedundantGroup] raise RedfishError {
  read_field(self.resource.json, "SensorGroup", parse_redundant_group)
}

///|
pub fn Sensor::enabled(self : Sensor) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Enabled", bool_value)
}

///|
/// Rotational speed reported separately from Reading, in revolutions per minute.
pub fn Sensor::speed_rpm(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "SpeedRPM", number_value)
}

///|
/// Acquisition timestamp in the sensor's original text and time zone.
pub fn Sensor::reading_time(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ReadingTime", string_value)
}

///|
/// Offset already applied by the sensor to produce Reading, in ReadingUnits.
pub fn Sensor::calibration_offset(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "Calibration", number_value)
}

///|
/// Last calibration timestamp as reported, preserving the offset and fractional seconds.
pub fn Sensor::calibration_time(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "CalibrationTime", string_value)
}

///|
/// Reported lower endpoint of the sensor's reading range, in ReadingUnits.
pub fn Sensor::reading_range_min(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ReadingRangeMin", number_value)
}

///|
/// Reported upper endpoint of the sensor's reading range, in ReadingUnits.
pub fn Sensor::reading_range_max(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ReadingRangeMax", number_value)
}

///|
/// Minimum allowable operating value reported for the monitored equipment.
pub fn Sensor::min_allowable_operating_value(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "MinAllowableOperatingValue", number_value)
}

///|
/// Maximum allowable operating value reported for the monitored equipment.
pub fn Sensor::max_allowable_operating_value(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "MaxAllowableOperatingValue", number_value)
}

///|
/// Reported minimum allowable operating value adjusted for environmental conditions.
pub fn Sensor::adjusted_min_allowable_operating_value(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "AdjustedMinAllowableOperatingValue", number_value)
}

///|
/// Reported maximum allowable operating value adjusted for environmental conditions.
pub fn Sensor::adjusted_max_allowable_operating_value(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "AdjustedMaxAllowableOperatingValue", number_value)
}

///|
/// Estimated +/- percent error reported as Accuracy (deprecated in Sensor v1.8).
pub fn Sensor::legacy_accuracy_percent(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "Accuracy", number_value)
}

///|
/// Power sensor utilization reported as LoadPercent (deprecated in Sensor v1.1).
pub fn Sensor::load_percent(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "LoadPercent", number_value)
}

///|
/// The service's RelatedItem count annotation, read independently of its links.
pub fn Sensor::related_item_count(self : Sensor) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RelatedItem@odata.count", model_integer)
}

///|
/// Reported maximum absolute deviation, expressed in ReadingUnits.
pub fn Sensor::reading_accuracy(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ReadingAccuracy", number_value)
}

///|
/// Reported number of significant digits in Reading.
pub fn Sensor::precision(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "Precision", number_value)
}

///|
/// Frame of reference explicitly reported for Reading.
pub fn Sensor::reading_basis(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ReadingBasis", string_value)
}

///|
/// Average reported by the sensor, expressed in ReadingUnits.
pub fn Sensor::average_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "AverageReading", number_value)
}

///|
/// Averaging duration as reported in the saved sensor record.
pub fn Sensor::averaging_interval(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AveragingInterval", string_value)
}

///|
/// Whether the sensor reports enough samples for the averaging interval.
pub fn Sensor::averaging_interval_achieved(self : Sensor) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "AveragingIntervalAchieved", bool_value)
}

///|
/// Peak value reported since the last metrics reset, in ReadingUnits.
pub fn Sensor::peak_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "PeakReading", number_value)
}

///|
/// Timestamp text reported for the peak reading.
pub fn Sensor::peak_reading_time(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PeakReadingTime", string_value)
}

///|
/// Lowest value reported since the last metrics reset, in ReadingUnits.
pub fn Sensor::lowest_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "LowestReading", number_value)
}

///|
/// Timestamp text reported for the lowest reading.
pub fn Sensor::lowest_reading_time(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "LowestReadingTime", string_value)
}

///|
/// Lowest reported reading within the sensor's averaging interval.
pub fn Sensor::lowest_interval_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "LowestIntervalReading", number_value)
}

///|
/// Peak reported reading within the sensor's averaging interval.
pub fn Sensor::peak_interval_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "PeakIntervalReading", number_value)
}

///|
/// Reported timestamp of the last reset of time-based sensor metrics.
pub fn Sensor::sensor_reset_time(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SensorResetTime", string_value)
}

///|
/// Total accumulation reported over the sensor's lifetime, in ReadingUnits.
pub fn Sensor::lifetime_reading(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "LifetimeReading", number_value)
}

///|
/// Original timestamp at which this sensor started its lifetime accumulation.
pub fn Sensor::lifetime_start_datetime(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "LifetimeStartDateTime", string_value)
}

///|
/// Apparent power reported by a power sensor, in volt-amperes.
pub fn Sensor::apparent_va(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ApparentVA", number_value)
}

///|
/// Reactive power reported by a power sensor, in reactive volt-amperes.
pub fn Sensor::reactive_var(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ReactiveVAR", number_value)
}

///|
/// Dimensionless power factor reported by a power sensor.
pub fn Sensor::power_factor(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "PowerFactor", number_value)
}

///|
/// Apparent energy reported by an EnergykWh sensor, in kilovolt-ampere-hours.
pub fn Sensor::apparent_kvah(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ApparentkVAh", number_value)
}

///|
/// Reactive energy reported by an EnergykWh sensor, in reactive kilovolt-ampere-hours.
pub fn Sensor::reactive_kvarh(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "ReactivekVARh", number_value)
}

///|
/// Total harmonic distortion reported as a percentage of the sensor reading.
pub fn Sensor::thd_percent(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "THDPercent", number_value)
}

///|
/// Reported dimensionless ratio of peak to RMS for the same line cycles.
pub fn Sensor::crest_factor(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "CrestFactor", number_value)
}

///|
/// Reported angle between current and voltage waveforms on a power sensor, in degrees.
pub fn Sensor::phase_angle_degrees(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "PhaseAngleDegrees", number_value)
}

///|
/// Combination of current-carrying conductors reported by this sensor.
pub fn Sensor::electrical_context(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ElectricalContext", string_value)
}

///|
/// Type of input voltage this sensor monitors, as reported.
pub fn Sensor::voltage_type(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "VoltageType", string_value)
}

///|
/// Component or region to which this sensor's measurement applies.
pub fn Sensor::physical_context(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PhysicalContext", string_value)
}

///|
/// Usage or sub-region reported for this sensor's measurement.
pub fn Sensor::physical_sub_context(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PhysicalSubContext", string_value)
}

///|
/// User-assigned sensor label, including a reported empty string.
pub fn Sensor::user_label(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
pub fn Sensor::manufacturer(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Manufacturer", string_value)
}

///|
pub fn Sensor::model(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Model", string_value)
}

///|
pub fn Sensor::part_number(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PartNumber", string_value)
}

///|
pub fn Sensor::spare_part_number(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SparePartNumber", string_value)
}

///|
pub fn Sensor::sku(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
pub fn Sensor::serial_number(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SerialNumber", string_value)
}

///|
/// Legacy numeric interval between sensor readings. Sensor v1.12.0 specifies no unit.
pub fn Sensor::sensing_frequency(self : Sensor) -> Field[Double] raise RedfishError {
  read_field(self.resource.json, "SensingFrequency", number_value)
}

///|
/// Reported interval between sensor readings, retaining the original duration text.
pub fn Sensor::sensing_interval(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SensingInterval", string_value)
}

///|
/// How this sensor reports that its reading is obtained.
pub fn Sensor::implementation(self : Sensor) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Implementation", string_value)
}
