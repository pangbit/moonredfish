///|
/// A singleton URI plus optional inline content, with consume-once shared state.
pub struct ResolvedLink {
  priv uri_value : String
  priv inlined : Json?
  priv consumed : Map[String, Bool]
  priv state_key : String
}

///|
/// Resolves a link without rejecting malformed shapes; they become an empty link.
/// A string @odata.id wins even when empty, otherwise href is used. Any other
/// property marks the object as potentially inline rather than a bare link.
///
/// ```mbt check
/// test {
///   let link = @moonredfish.resolve_link({
///     "@odata.id": "/redfish/v1/AccountService",
///   })
///   assert_eq(link.uri(), "/redfish/v1/AccountService")
///   let read = async fn(client : @moonredfish.Client) {
///     ignore(client.resolve_or_get(link, resource => resource))
///   }
///   ignore(read)
/// }
/// ```
pub fn resolve_link(value : Json) -> ResolvedLink {
  let uri_value = match value {
    Object(fields) =>
      match fields.get("@odata.id") {
        Some(String(uri)) => uri
        _ => optional_string(value, "href").unwrap_or("")
      }
    _ => ""
  }
  let inlined = match value {
    Object(fields) =>
      if fields.keys().any(name => name != "@odata.id" && name != "href") {
        Some(value)
      } else {
        None
      }
    _ => None
  }
  { uri_value, inlined, consumed: Map([]), state_key: "inline", }
}

///|
fn resolved_link_with_state(
  value : Json,
  consumed : Map[String, Bool],
  state_key : String,
) -> ResolvedLink {
  { ..resolve_link(value), consumed, state_key, }
}

///|
/// Returns the advertised URI, or an empty string when no usable URI was present.
pub fn ResolvedLink::uri(self : ResolvedLink) -> String {
  self.uri_value
}

///|
/// Uses inline content at most once, then reads the advertised URI with existing
/// path, response-body and operation-time limits. Empty results are always Null.
/// Query options and complete GoFish error/scheduler behavior remain unmapped.
pub async fn[T] Client::resolve_or_get(
  self : Client,
  link : ResolvedLink,
  decode : (Resource) -> T raise RedfishError,
) -> Field[T] {
  if link.inlined is Some(raw) && !link.consumed.contains(link.state_key) {
    link.consumed[link.state_key] = true
    let inline = service_inline_resource(raw) catch { _ => None }
    if inline is Some(resource) {
      if resource.id.unwrap_or("") != "" {
        match read_field(raw, "@Message.ExtendedInfo", typed_collection_array) {
          Value(info) if !info.is_empty() =>
            raise InvalidResponse(
              "inline resource reports extended error information",
            )
          _ => ()
        }
        return Value(decode(resource))
      }
      if resource.uri != "" {
        return Value(decode(self.read_service_resource(resource.uri)))
      }
    }
  }
  if link.uri_value == "" {
    Null
  } else {
    Value(decode(self.read_service_resource(link.uri_value)))
  }
}
