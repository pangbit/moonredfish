///|
pub type SessionTypes = String

///|
pub const HostConsoleSessionTypes : SessionTypes = "HostConsole"

///|
pub const ManagerConsoleSessionTypes : SessionTypes = "ManagerConsole"

///|
pub const IPMISessionTypes : SessionTypes = "IPMI"

///|
pub const KVMIPSessionTypes : SessionTypes = "KVMIP"

///|
pub const OEMSessionTypes : SessionTypes = "OEM"

///|
pub const RedfishSessionTypes : SessionTypes = "Redfish"

///|
pub const VirtualMediaSessionTypes : SessionTypes = "VirtualMedia"

///|
pub const WebUISessionTypes : SessionTypes = "WebUI"

///|
pub const OutboundConnectionSessionTypes : SessionTypes = "OutboundConnection"

///|
/// Reported session metadata. Password and Token are deliberately not exposed as
/// typed fields; their original JSON presence remains in Resource.json when supplied.
pub struct Session {
  resource : Resource
  client_origin_ip_address : Field[String]
  context : Field[String]
  created_time : Field[String]
  expiration_time : Field[String]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  oem_session_type : Field[String]
  roles : Field[Array[String]]
  session_type : Field[SessionTypes]
  user_name : Field[String]
}

///|
/// Decodes session metadata using Go scalar and nil-slice defaults.
///
/// ```mbt check
/// test {
///   let session = @moonredfish.parse_resource(
///     "/redfish/v1/SessionService/Sessions/1",
///     {
///       "UserName": "synthetic-user",
///       "SessionType": "Redfish",
///       "Roles": ["Administrator"],
///     },
///   ).session()
///   assert_eq(
///     session.session_type.value(),
///     Some(@moonredfish.RedfishSessionTypes),
///   )
///   assert_eq(session.user_name.value(), Some("synthetic-user"))
///   assert_eq(session.roles.value(), Some(["Administrator"]))
/// }
/// ```
pub fn Resource::session(self : Resource) -> Session raise RedfishError {
  {
    resource: self,
    client_origin_ip_address: model_string(self.json, "ClientOriginIPAddress"),
    context: model_string(self.json, "Context"),
    created_time: model_string(self.json, "CreatedTime"),
    expiration_time: model_string(self.json, "ExpirationTime"),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    oem_session_type: model_string(self.json, "OemSessionType"),
    roles: model_strings(self.json, "Roles"),
    session_type: model_string(self.json, "SessionType"),
    user_name: model_string(self.json, "UserName"),
  }
}

///|
/// Fetches one session URI and decodes only its reported metadata.
pub async fn Client::get_session(self : Client, path : String) -> Session {
  self.get(path).session()
}

///|
/// Reads session collection pages and members through the shared typed reader.
pub async fn Client::list_referenced_sessions(
  self : Client,
  path : String,
) -> TypedCollection[Session] {
  self.get_collection_objects(path, Resource::session)
}
