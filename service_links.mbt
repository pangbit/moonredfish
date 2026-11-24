///|
/// Resolves the three service singleton links using GoFish's consume-once inline rule.
/// Resource copies share consumption state; parsed JSON is never changed.
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     root : @moonredfish.Resource,
///   ) {
///     ignore(client.account_service(root))
///     match client.certificate_service(root) {
///       Value(service) => ignore(client.certificate_locations(service))
///       Missing | Null => ()
///     }
///   }
///   ignore(read)
/// }
/// ```
async fn Client::resolved_service_resource(
  self : Client,
  owner : Resource,
  key : String,
) -> Field[Resource] {
  guard owner.json is Object(owner_fields) else { return Null }
  guard owner_fields.get(key) is Some(raw) else { return Null }
  self.resolve_or_get(
    resolved_link_with_state(raw, owner.consumed_singletons, key),
    resource => resource,
  )
}

///|
async fn Client::read_service_resource(
  self : Client,
  path : String,
) -> Resource {
  let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
  @async.with_timeout(
    self.operation_timeout_ms,
    async fn() { self.read_resource(path, budget~) },
    error=OperationTimeout,
  )
}

///|
fn service_inline_resource(raw : Json) -> Resource? raise RedfishError {
  Some({
    uri: model_string(raw, "@odata.id").value().unwrap_or(""),
    id: model_string(raw, "Id").value(),
    name: model_string(raw, "Name").value(),
    resource_type: model_string(raw, "@odata.type").value(),
    json: raw,
    consumed_singletons: Map([]),
    etag: model_string(raw, "@odata.etag").value().unwrap_or(""),
    raw_data: b"",
    strip_etag_quotes: false,
    disable_etag_match: false,
  })
}
