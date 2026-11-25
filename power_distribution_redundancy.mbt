///|
/// Returns the single reported mains group without fetching input circuits.
pub fn PowerDistribution::mains_redundancy(
  self : PowerDistribution,
) -> Field[RedundantGroup] raise RedfishError {
  read_field(self.resource.json, "MainsRedundancy", parse_redundant_group)
}

///|
/// Returns distribution-unit group declarations without following their members.
pub fn PowerDistribution::distribution_redundancy(
  self : PowerDistribution,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  read_array(self.resource.json, "PowerDistributionRedundancy", parse_redundant_group)
}
