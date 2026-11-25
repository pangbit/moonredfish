///|
/// Reported event service capabilities. Stream addresses are metadata only.
pub struct EventService {
  resource : Resource
  service_enabled : Field[Bool]
  delivery_retry_attempts : Field[Int64]
  delivery_retry_interval_seconds : Field[Int64]
  event_format_types : Field[Array[Field[String]]]
  registry_prefixes : Field[Array[Field[String]]]
  resource_types : Field[Array[Field[String]]]
  server_sent_event_uri : Field[String]
  status : Field[Health]
}

///|
fn parse_event_capability_name(value : Json) -> Field[String] raise RedfishError {
  if value is Null { Null } else { Value(string_value(value)) }
}

///|
/// Decodes only the reported service summary, without using stream or target URIs.
pub fn Resource::event_service(self : Resource) -> EventService raise RedfishError {
  let json = self.json
  {
    resource: self,
    service_enabled: read_field(json, "ServiceEnabled", bool_value),
    delivery_retry_attempts: read_field(json, "DeliveryRetryAttempts", model_integer),
    delivery_retry_interval_seconds: read_field(json, "DeliveryRetryIntervalSeconds", model_integer),
    event_format_types: read_array(json, "EventFormatTypes", parse_event_capability_name),
    registry_prefixes: read_array(json, "RegistryPrefixes", parse_event_capability_name),
    resource_types: read_array(json, "ResourceTypes", parse_event_capability_name),
    server_sent_event_uri: read_field(json, "ServerSentEventUri", string_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads an event service summary at an already-known URI.
pub async fn Client::get_event_service(self : Client, path : String) -> EventService {
  self.get(path).event_service()
}

///|
/// Reads only the EventService explicitly declared by the service root.
pub async fn Client::event_service(self : Client, root : Resource) -> Field[EventService] {
  self.linked_inventory_singleton(root, "EventService", Resource::event_service)
}
