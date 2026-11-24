///|
async fn read_maintenance_window(
  client : Client,
  path : String,
) -> Field[Resource] {
  if path == "" {
    Null
  } else {
    Value(client.get(path))
  }
}

///|
/// Reads the explicit MaintenanceWindowResource as a generic Entity.
/// Inline fields in the Link do not replace its advertised GET.
pub async fn Settings::maintenance_window_resource(
  self : Settings,
  client : Client,
) -> Field[Resource] {
  read_maintenance_window(client, self.maintenance_window_path)
}

///|
/// Reads OperationApplyTimeSupport's explicit maintenance-window Entity.
pub async fn OperationApplyTimeSupport::maintenance_window_resource(
  self : OperationApplyTimeSupport,
  client : Client,
) -> Field[Resource] {
  read_maintenance_window(client, self.maintenance_window_path)
}
