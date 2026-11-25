///|
/// Selected declared schedule settings, not an active scheduler or timestamp.
pub struct MetricReportSchedule {
  recurrence_interval : Field[String]
  max_occurrences : Field[Int64]
}

///|
/// Reported configuration for an existing telemetry definition.
pub struct MetricReportDefinition {
  resource : Resource
  definition_type : Field[String]
  enabled : Field[Bool]
  schedule : Field[MetricReportSchedule]
  report_updates : Field[String]
  report_timespan : Field[String]
  metric_report_uri : Field[String]
  status : Field[Health]
}

///|
fn parse_metric_report_schedule(json : Json) -> MetricReportSchedule raise RedfishError {
  {
    recurrence_interval: read_field(json, "RecurrenceInterval", string_value),
    max_occurrences: read_field(json, "MaxOccurrences", model_integer),
  }
}

///|
/// Decodes definition settings without dereferencing report, metric or trigger links.
pub fn Resource::metric_report_definition(
  self : Resource,
) -> MetricReportDefinition raise RedfishError {
  let json = self.json
  {
    resource: self,
    definition_type: read_field(json, "MetricReportDefinitionType", string_value),
    enabled: read_field(json, "MetricReportDefinitionEnabled", bool_value),
    schedule: read_field(json, "Schedule", parse_metric_report_schedule),
    report_updates: read_field(json, "ReportUpdates", string_value),
    report_timespan: read_field(json, "ReportTimespan", string_value),
    metric_report_uri: read_field(json, "MetricReport", link_uri),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a known report definition, not the report itself.
pub async fn Client::get_metric_report_definition(
  self : Client,
  path : String,
) -> MetricReportDefinition {
  self.get(path).metric_report_definition()
}

///|
/// Reads only the service's advertised definition collection and its members.
pub async fn TelemetryService::metric_report_definitions(
  self : TelemetryService,
  client : Client,
) -> TypedCollection[MetricReportDefinition] {
  // Do not let caller defaults ask the service to expand a definition's
  // linked MetricReport, which can generate data for OnRequest definitions.
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.metric_report_definitions_uri.value().unwrap_or(""),
    Resource::metric_report_definition,
  )
}

///|
/// Explicitly reads the definition declared by already-available report data.
pub async fn MetricReport::metric_report_definition(
  self : MetricReport,
  client : Client,
) -> Field[MetricReportDefinition] {
  client.linked_inventory_singleton(
    self.resource,
    "MetricReportDefinition",
    Resource::metric_report_definition,
  )
}
