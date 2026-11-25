///|
/// Reported telemetry capabilities and collection declarations, not a scheduler.
pub struct TelemetryService {
  resource : Resource
  service_enabled : Field[Bool]
  min_collection_interval : Field[String]
  max_reports : Field[Int64]
  metric_reports_uri : Field[String]
  metric_report_definitions_uri : Field[String]
  status : Field[Health]
}

///|
/// Reads telemetry service metadata without following report or action links.
pub fn Resource::telemetry_service(
  self : Resource,
) -> TelemetryService raise RedfishError {
  let json = self.json
  {
    resource: self,
    service_enabled: read_field(json, "ServiceEnabled", bool_value),
    min_collection_interval: read_field(json, "MinCollectionInterval", string_value),
    max_reports: read_field(json, "MaxReports", model_integer),
    metric_reports_uri: read_field(json, "MetricReports", link_uri),
    metric_report_definitions_uri: read_field(json, "MetricReportDefinitions", link_uri),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a telemetry service at its known URI.
pub async fn Client::get_telemetry_service(
  self : Client,
  path : String,
) -> TelemetryService {
  self.get(path).telemetry_service()
}

///|
/// Reads the telemetry service explicitly advertised by the service root.
pub async fn Client::telemetry_service(
  self : Client,
  root : Resource,
) -> Field[TelemetryService] {
  self.linked_inventory_singleton(root, "TelemetryService", Resource::telemetry_service)
}
