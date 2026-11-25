///|
/// The budget currently allocated and the budget requested for future use.
pub struct PowerAllocation {
  allocated_watts : Field[Double]
  requested_watts : Field[Double]
}

///|
/// The subsystem's reported power budget and status, not measured output power.
pub struct PowerSubsystemSummary {
  resource : Resource
  capacity_watts : Field[Double]
  allocation : Field[PowerAllocation]
  status : Field[Health]
}

///|
fn parse_power_allocation(json : Json) -> PowerAllocation raise RedfishError {
  {
    allocated_watts: read_field(json, "AllocatedWatts", number_value),
    requested_watts: read_field(json, "RequestedWatts", number_value),
  }
}

///|
/// Decodes the advertised subsystem's summary locally. It does not fetch
/// supplies, batteries or metrics and does not change any allocation.
pub fn Resource::power_subsystem_summary(
  self : Resource,
) -> PowerSubsystemSummary raise RedfishError {
  {
    resource: self,
    capacity_watts: read_field(self.json, "CapacityWatts", number_value),
    allocation: read_field(self.json, "Allocation", parse_power_allocation),
    status: read_field(self.json, "Status", parse_health),
  }
}
