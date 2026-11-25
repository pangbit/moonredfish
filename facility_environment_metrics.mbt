///|
/// Reads the facility's declared environment, not its separate outdoor metrics.
pub async fn Facility::environment_metrics(
  self : Facility,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads the facility's declared outdoor ambient environment only.
pub async fn Facility::ambient_metrics(
  self : Facility,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "AmbientMetrics",
    Resource::environment_metrics,
  )
}
