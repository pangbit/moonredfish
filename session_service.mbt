///|
/// Reported session-service settings. Values are never applied or used to alter sessions.
pub struct SessionService {
  resource : Resource
  absolute_session_timeout : Field[UInt64]
  absolute_session_timeout_enabled : Field[Bool]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  service_enabled : Field[Bool]
  session_timeout : Field[UInt64]
  status : Field[Health]
  priv sessions_path : String
}

///|
/// Decodes session-service metadata without updating it or discovering a fallback URI.
///
/// ```mbt check
/// test {
///   let service = @moonredfish.parse_resource("/redfish/v1/SessionService", {
///     "AbsoluteSessionTimeout": 3600,
///     "AbsoluteSessionTimeoutEnabled": true,
///     "ServiceEnabled": true,
///     "SessionTimeout": 600,
///     "Sessions": { "@odata.id": "/redfish/v1/SessionService/Sessions" },
///   }).session_service()
///   assert_eq(service.absolute_session_timeout.value(), Some(3600UL))
///   assert_eq(service.absolute_session_timeout_enabled.value(), Some(true))
///   assert_eq(service.session_timeout.value(), Some(600UL))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_session_service(uri))
///     ignore(client.list_referenced_session_services(uri).failures)
///     ignore(service.sessions(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::session_service(
  self : Resource,
) -> SessionService raise RedfishError {
  let sessions_path = match self.json {
    { "Sessions": value, .. } => collection_link(value)
    _ => ""
  }
  let status = model_object(self.json, "Status")
  {
    resource: self,
    absolute_session_timeout: model_uint(self.json, "AbsoluteSessionTimeout"),
    absolute_session_timeout_enabled: model_bool(
      self.json,
      "AbsoluteSessionTimeoutEnabled",
    ),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    service_enabled: model_bool(self.json, "ServiceEnabled"),
    session_timeout: model_uint(self.json, "SessionTimeout"),
    status: Value({
      json: status,
      state: model_string(status, "State"),
      health: model_string(status, "Health"),
      health_rollup: model_string(status, "HealthRollup"),
    }),
    sessions_path,
  }
}

///|
/// Reads one SessionService with existing byte, operation, path and transport limits.
pub async fn Client::get_session_service(
  self : Client,
  path : String,
) -> SessionService {
  self.read_service_resource(path).session_service()
}

///|
/// Reads SessionService collections through the shared partial-result reader.
pub async fn Client::list_referenced_session_services(
  self : Client,
  path : String,
) -> TypedCollection[SessionService] {
  self.read_typed_collection(path, Resource::session_service)
}

///|
/// Reads the explicit Sessions collection, or returns nil items without a GET.
/// This method does not use ServiceRoot discovery or a constructed fallback URI.
pub async fn SessionService::sessions(
  self : SessionService,
  client : Client,
) -> TypedCollection[Session] {
  client.list_referenced_sessions(self.sessions_path)
}
