///|
/// The service's declared interpretation of a metric, without applying it.
pub struct MetricDefinition {
  resource : Resource
  metric_type : Field[String]
  metric_data_type : Field[String]
  implementation : Field[String]
  units : Field[String]
  is_linear : Field[Bool]
  precision : Field[Int64]
  physical_context : Field[String]
  sensing_interval : Field[String]
}

///|
/// Decodes definition metadata without evaluating calculations or property selectors.
pub fn Resource::metric_definition(
  self : Resource,
) -> MetricDefinition raise RedfishError {
  let json = self.json
  {
    resource: self,
    metric_type: read_field(json, "MetricType", string_value),
    metric_data_type: read_field(json, "MetricDataType", string_value),
    implementation: read_field(json, "Implementation", string_value),
    units: read_field(json, "Units", string_value),
    is_linear: read_field(json, "IsLinear", bool_value),
    precision: read_field(json, "Precision", model_integer),
    physical_context: read_field(json, "PhysicalContext", string_value),
    sensing_interval: read_field(json, "SensingInterval", string_value),
  }
}

///|
/// Reads a metric definition whose URI is already known.
pub async fn Client::get_metric_definition(
  self : Client,
  path : String,
) -> MetricDefinition {
  self.get(path).metric_definition()
}

///|
/// Returns the declared metric-definition collection URI without a request.
pub fn TelemetryService::metric_definitions_link(
  self : TelemetryService,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "MetricDefinitions", link_uri)
}

///|
/// Reads only advertised metric definitions, without default expansion.
pub async fn TelemetryService::metric_definitions(
  self : TelemetryService,
  client : Client,
) -> TypedCollection[MetricDefinition] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    self.metric_definitions_link().value().unwrap_or(""),
    Resource::metric_definition,
  )
}

///|
/// Returns only the sample's explicit legacy MetricDefinition URI.
/// MetricId and MetricProperty do not supply fallback addresses.
pub fn MetricValue::metric_definition_link(
  self : MetricValue,
) -> Field[String] raise RedfishError {
  read_field(self.json, "MetricDefinition", link_uri)
}

///|
/// Explicitly reads a legacy-linked definition, without fetching sample data.
pub async fn MetricValue::metric_definition(
  self : MetricValue,
  client : Client,
) -> Field[MetricDefinition] {
  match self.metric_definition_link() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_metric_definition(uri))
  }
}
