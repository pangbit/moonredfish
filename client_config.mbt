///|
/// Imported session credentials. Avoid printing the token or storing it in logs.
pub struct ClientSession {
  priv id_value : String
  priv token_value : String
}

///|
/// Creates imported session credentials for connect.
pub fn ClientSession::new(id : String, token : String) -> ClientSession {
  { id_value: id, token_value: token, }
}

///|
/// Returns the session resource URI.
pub fn ClientSession::id(self : ClientSession) -> String {
  self.id_value
}

///|
/// Returns the session token for authentication use, not for display.
pub fn ClientSession::token(self : ClientSession) -> String {
  self.token_value
}

///|
/// Native connection settings. Unsupported Go transport/dump options are not
/// represented; BasicAuth is rejected explicitly rather than silently ignored.
pub struct ClientConfig {
  endpoint : String
  username : String
  password : String
  session : ClientSession?
  basic_auth : Bool
  auto_expand : Bool
  auto_expand_levels : UInt64
  ca_file : String?
  allow_loopback_http : Bool
  timeout_ms : Int32
  max_response_bytes : Int32
  max_pages : Int32
  detailed_errors : Bool
  max_members : Int32
  max_total_response_bytes : Int32
  operation_timeout_ms : Int32
  default_query_options : Array[QueryGroupOption]
}

///|
/// Creates connection settings with anonymous defaults and native resource limits.
pub fn ClientConfig::new(
  endpoint : String,
  username~ : String = "",
  password~ : String = "",
  session? : ClientSession,
  basic_auth~ : Bool = false,
  auto_expand~ : Bool = false,
  auto_expand_levels~ : UInt64 = 0UL,
  ca_file? : String,
  allow_loopback_http~ : Bool = false,
  timeout_ms~ : Int32 = 10000,
  max_response_bytes~ : Int32 = 4194304,
  max_pages~ : Int32 = 100,
  detailed_errors~ : Bool = false,
  max_members~ : Int32 = 10000,
  max_total_response_bytes~ : Int32 = 16777216,
  operation_timeout_ms~ : Int32 = 60000,
  default_query_options~ : Array[QueryGroupOption] = [],
) -> ClientConfig {
  {
    endpoint,
    username,
    password,
    session,
    basic_auth,
    auto_expand,
    auto_expand_levels,
    ca_file,
    allow_loopback_http,
    timeout_ms,
    max_response_bytes,
    max_pages,
    detailed_errors,
    max_members,
    max_total_response_bytes,
    operation_timeout_ms,
    default_query_options,
  }
}

///|
/// Returns the ServiceRoot cached by connect, or None for a lazy Client::new.
pub fn Client::get_service(self : Client) -> Resource? {
  self.service
}

///|
fn validate_session_token(token : String) -> Unit raise RedfishError {
  if token.is_empty() {
    raise InvalidResponse("session token unavailable")
  }
  for c in token {
    if c <= ' ' || c >= '\u{7f}' {
      raise InvalidResponse("invalid session token")
    }
  }
}

///|
fn auto_expand_options(
  root : Resource,
  levels : UInt64,
) -> Array[QueryOption] raise RedfishError {
  let features = model_object(root.json, "ProtocolFeaturesSupported")
  let expand_query = model_object(features, "ExpandQuery")
  let expand = if model_bool(expand_query, "NoLinks").value().unwrap_or(false) {
    ExpandOptionPeriod
  } else if model_bool(expand_query, "Links").value().unwrap_or(false) {
    ExpandOptionTilde
  } else if model_bool(expand_query, "ExpandAll").value().unwrap_or(false) {
    ExpandOptionAsterisk
  } else {
    ExpandNone
  }
  let options : Array[QueryOption] = []
  if expand != ExpandNone {
    options.push(with_expand(expand))
    options.push(with_expand_fallback(true))
    if levels > 0 && model_bool(expand_query, "Levels").value().unwrap_or(false) {
      let max_levels = model_uint(expand_query, "MaxLevels")
        .value()
        .unwrap_or(0UL)
      let capped = if max_levels > 0 && levels > max_levels {
        max_levels
      } else {
        levels
      }
      let bounded = if capped > 2147483647UL { 2147483647UL } else { capped }
      options.push(with_expand_level(bounded.to_int()))
    }
  }
  options
}

///|
/// Connects eagerly, then applies imported or newly created authentication.
/// BasicAuth is rejected before network access. Context cancellation is native
/// to the async task performing this call and all subsequent requests.
pub async fn connect(config : ClientConfig) -> Client {
  if config.basic_auth {
    raise InvalidOptions
  }
  let client = Client::new(
    config.endpoint,
    ca_file?=config.ca_file,
    allow_loopback_http=config.allow_loopback_http,
    timeout_ms=config.timeout_ms,
    max_response_bytes=config.max_response_bytes,
    max_pages=config.max_pages,
    detailed_errors=config.detailed_errors,
    max_members=config.max_members,
    max_total_response_bytes=config.max_total_response_bytes,
    operation_timeout_ms=config.operation_timeout_ms,
    default_query_options=config.default_query_options,
  )
  let root = client.service_root()
  if config.auto_expand {
    client.default_query_options.push(
      with_collection_query_opts(
        auto_expand_options(root, config.auto_expand_levels),
      ),
    )
  }
  if config.session is Some(session) {
    let collection = session_collection_link(root.json).unwrap_or(
      "/redfish/v1/SessionService/Sessions",
    )
    validate_session_location(session.id_value, collection~)
    validate_session_token(session.token_value)
    client.token = Some(session.token_value)
    client.session_uri = Some(session.id_value)
  } else if config.username != "" {
    let collection = session_collection_link(root.json).unwrap_or(
      "/redfish/v1/SessionService/Sessions",
    )
    client.login_with_collection(config.username, config.password, collection)
  }
  client.service = Some(root)
  client
}

///|
/// Connects anonymously and eagerly caches ServiceRoot.
///
/// ```mbt check
/// test {
///   let read = async fn(endpoint : String) {
///     let client = @moonredfish.connect_default(endpoint)
///     ignore(client.get_service())
///   }
///   ignore(read)
/// }
/// ```
pub async fn connect_default(
  endpoint : String,
  allow_loopback_http~ : Bool = false,
) -> Client {
  connect(ClientConfig::new(endpoint, allow_loopback_http~))
}

///|
/// Equivalent to connect, with cancellation governed by the caller's async task.
pub async fn connect_context(config : ClientConfig) -> Client {
  connect(config)
}

///|
/// Equivalent to connect_default, with native async cancellation.
pub async fn connect_default_context(
  endpoint : String,
  allow_loopback_http~ : Bool = false,
) -> Client {
  connect_default(endpoint, allow_loopback_http~)
}
