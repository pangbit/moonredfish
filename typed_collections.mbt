///|
/// Successful typed reads and per-URI failures may coexist.
/// Null items represent a Go nil slice, including an empty collection.
pub struct TypedCollection[T] {
  items : Field[Array[T]]
  failures : Map[String, Error]
}

///|
/// The first page at which typed collection traversal stopped, not a member error.
/// Page numbers start at one. The path omits its query and can be absent for an
/// invalid or oversized target; retain request URIs separately if exact cursor
/// recovery is required. The reason is a bounded category, never a response body.
#derive(@debug.Debug)
pub struct CollectionPageDiagnostic {
  page_number : Int32
  path : String?
  reason : String
}

///|
pub extend CollectionPageDiagnostic with @debug.Debug::{to_repr}

///|
/// Collection failures with bounded, structured diagnostic text.
///
/// ```mbt check
/// test {
///   let error = @moonredfish.CollectionError::new()
///   assert_true(error.is_empty())
///   assert_eq(error.to_string(), "failed to retrieve some items: []")
/// }
/// ```
pub suberror CollectionError {
  Failures(Map[String, Error])
}

///|
/// Creates an empty error by default, or reuses the supplied failure map.
pub fn CollectionError::new(
  failures~ : Map[String, Error] = Map([]),
) -> CollectionError {
  Failures(failures)
}

///|
/// Returns true when the failure map is empty.
pub fn CollectionError::is_empty(self : CollectionError) -> Bool {
  match self {
    Failures(failures) => failures.is_empty()
  }
}

///|
fn collection_error_text(error : Error) -> String {
  match error {
    InvalidEndpoint => "invalid endpoint"
    InvalidPath => "invalid path"
    InvalidOptions => "invalid options"
    InvalidResponse(_) => "invalid response"
    ParameterNotFound => "parameter not found"
    ActionInfoNotSupported => "action info not supported"
    HttpStatus(status) => "HTTP " + status.to_string()
    DetailedHttpStatus(info) => "HTTP " + info.status.to_string()
    NotModified => "not modified"
    ResponseTooLarge => "response too large"
    PageLimit => "page limit"
    PaginationCycle => "pagination cycle"
    MemberLimit => "member limit"
    TotalResponseTooLarge => "total response too large"
    OperationTimeout => "operation timeout"
    SessionAlreadyActive => "session already active"
    SessionBusy => "session busy"
    NoSession => "no session"
    _ => "error"
  }
}

///|
fn collection_page_diagnostic_path(target : String) -> String? {
  let end = target.find("?").unwrap_or(target.length())
  guard end <= 512 else { return None }
  let path = target[:end].to_owned()
  guard !path.iter().any(c => c > '~') else { return None }
  validate_path(path) catch {
    _ => return None
  }
  Some(path)
}

///|
/// Formats link/error entries with bounded categories; map iteration order is unspecified.
pub fn CollectionError::to_string(self : CollectionError) -> String {
  match self {
    Failures(failures) => {
      let entity_errors : Array[Json] = []
      for link, error in failures {
        entity_errors.push({
          "link": @json.to_json(link),
          "error": @json.to_json(collection_error_text(error)),
        })
      }
      "failed to retrieve some items: " +
      @json.to_json(entity_errors).stringify()
    }
  }
}

///|
pub extend CollectionError with @debug.Debug::{to_repr}

///|
pub impl @debug.Debug for CollectionError with fn to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
/// Returns the failures as an error, or None when the collection has no failures.
pub fn[T] TypedCollection::collection_error(
  self : TypedCollection[T],
) -> CollectionError? {
  if self.failures.is_empty() {
    None
  } else {
    Some(CollectionError::new(failures=self.failures))
  }
}

///|
/// Reads collection pages and resolves members with a caller-selected public decoder.
/// Query options and concurrent scheduling are outside this entry point's current contract.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, path : String) {
///     ignore(
///       client.get_collection_objects(path, @moonredfish.Resource::certificate),
///     )
///     ignore(client.get_objects([path], @moonredfish.Resource::certificate))
///   }
///   ignore(read)
/// }
/// ```
pub async fn[T] Client::get_collection_objects(
  self : Client,
  path : String,
  decode : (Resource) -> T raise RedfishError,
  query~ : Array[QueryGroupOption] = [],
) -> TypedCollection[T] {
  self.read_typed_collection(path, decode, query~)
}

///|
/// Like `get_collection_objects`, also reports the first failed collection page
/// without additional reads. A guard such as the page limit can stop traversal
/// before a request. Member errors and unattributed operation timeouts are not
/// page diagnostics. The original failure keys and budgets are unchanged.
/// `require_members_array=true` opts into rejecting fetched pages without an
/// explicit Members array. It does not validate the rest of the schema.
pub async fn[T] Client::get_collection_objects_with_page_diagnostic(
  self : Client,
  path : String,
  decode : (Resource) -> T raise RedfishError,
  query~ : Array[QueryGroupOption] = [],
  require_members_array~ : Bool = false,
) -> (TypedCollection[T], CollectionPageDiagnostic?) {
  let mut diagnostic : CollectionPageDiagnostic? = None
  let result = self.read_typed_collection(
    path,
    decode,
    query~,
    require_members_array~,
    on_page_failure=Some((target, number, error) => {
      diagnostic = Some({
        page_number: number,
        path: collection_page_diagnostic_path(target),
        reason: collection_error_text(error),
      })
    }),
  )
  (result, diagnostic)
}

///|
/// Reads each URI occurrence with the same partial-result contract as typed collections.
pub async fn[T] Client::get_objects(
  self : Client,
  paths : Array[String],
  decode : (Resource) -> T raise RedfishError,
) -> TypedCollection[T] {
  self.read_typed_links(paths, decode)
}

///|
/// Reads the supplied ManagerAccount collection with existing selected account decoding.
/// Does not follow Roles, Certificates or Keys or change account state.
pub async fn Client::list_referenced_manager_accounts(
  self : Client,
  path : String,
) -> TypedCollection[ManagerAccount] {
  self.read_typed_collection(path, Resource::manager_account)
}

///|
/// Reads the supplied Role collection without deriving effective permissions.
pub async fn Client::list_referenced_roles(
  self : Client,
  path : String,
) -> TypedCollection[Role] {
  self.read_typed_collection(path, Resource::role)
}

///|
/// Reads the supplied Certificate collection without certificate or key operations.
/// Pages and members retain service order and duplicates; inline members with Id
/// need no GET. Empty links/collections return nil. Page and member errors retain
/// successful items in the result. Resolution is sequential under existing budgets.
/// Certificates and Boot.Certificates navigation reuse this result contract.
/// Other owner navigations retain their separate contracts.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, path : String) {
///     ignore(client.list_referenced_manager_accounts(path).failures)
///     ignore(client.list_referenced_roles(path).items)
///     ignore(client.list_referenced_certificates(path).items)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::list_referenced_certificates(
  self : Client,
  path : String,
) -> TypedCollection[Certificate] {
  self.get_collection_objects(path, Resource::certificate)
}

///|
async fn[T] Client::read_typed_collection(
  self : Client,
  path : String,
  decode : (Resource) -> T raise RedfishError,
  inline_error~ : String = "inline resource reports extended error information",
  query~ : Array[QueryGroupOption] = [],
  on_page_failure~ : ((String, Int32, Error) -> Unit)? = None,
  require_members_array~ : Bool = false,
) -> TypedCollection[T] {
  self.collect_typed_resources(
    path,
    decode,
    async fn(uri, budget) { self.read_resource(uri, budget~) },
    inline_error,
    query,
    on_page_failure~,
    require_members_array~,
  )
}

///|
async fn[T] Client::collect_typed_resources(
  self : Client,
  path : String,
  decode : (Resource) -> T raise RedfishError,
  read : async (String, ReadBudget) -> Resource,
  inline_error : String,
  query : Array[QueryGroupOption],
  on_page_failure~ : ((String, Int32, Error) -> Unit)? = None,
  require_members_array~ : Bool = false,
) -> TypedCollection[T] {
  let items = []
  let failures : Map[String, Error] = Map([])
  if path != "" {
    let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
    @async.with_timeout(
      self.operation_timeout_ms,
      async fn() {
        let members : Array[(Resource, T)] = []
        let seen : Map[String, Bool] = Map([])
        let mut next = path
        let mut page_options = query
        let mut page_number = 0
        try {
          while next != "" {
            page_number += 1
            if seen.contains(next) {
              raise PaginationCycle
            }
            if seen.length() >= self.max_pages {
              raise PageLimit
            }
            seen[next] = true
            let request_path = self.build_query(next, true, page_options)
            let page = read(request_path, budget) catch {
              error => {
                let query_group = self.build_query_group(page_options)
                if query_group.query_collection.expand_fallback &&
                  query_group.query_collection.expand != ExpandNone {
                  let fallback_options = page_options.copy()
                  fallback_options.push(
                    with_collection_query_opts([with_expand(ExpandNone)]),
                  )
                  let fallback_path = self.build_query(
                    next, true, fallback_options,
                  )
                  read(fallback_path, budget)
                } else {
                  raise error
                }
              }
            }
            if require_members_array &&
              !(page.json is { "Members": Array(_), .. }) {
              raise InvalidResponse("expected an explicit Members array")
            }
            let (page_members, continuation) = typed_collection_page(
              page, decode,
            )
            if page_members.length() > self.max_members - members.length() {
              raise MemberLimit
            }
            members.append(page_members)
            next = continuation
            page_options = []
          }
        } catch {
          error => {
            failures[path] = error
            if on_page_failure is Some(record) {
              record(next, page_number, error)
            }
          }
        }
        for (resource, item) in members {
          let uri = resource.uri
          try {
            if resource.id.unwrap_or("") != "" {
              match
                read_field(
                  resource.json,
                  "@Message.ExtendedInfo",
                  typed_collection_array,
                ) {
                Value(info) if !info.is_empty() =>
                  raise InvalidResponse(inline_error)
                _ => ()
              }
              items.push(item)
            } else if uri != "" {
              items.push(decode(read(uri, budget)))
            }
          } catch {
            error => failures[uri] = error
          }
        }
      },
      error=OperationTimeout,
    ) catch {
      error => failures[path] = error
    }
  }
  { items: if items.is_empty() { Null } else { Value(items) }, failures, }
}

///|
fn typed_collection_array(value : Json) -> Array[Json] raise RedfishError {
  guard value is Array(items) else { raise InvalidResponse("expected array") }
  items
}

///|
fn[T] typed_collection_page(
  page : Resource,
  decode : (Resource) -> T raise RedfishError,
) -> (Array[(Resource, T)], String) raise RedfishError {
  let next = model_string(page.json, "Members@odata.nextLink")
    .value()
    .unwrap_or("")
  let members = []
  match read_field(page.json, "Members", typed_collection_array) {
    Missing | Null => ()
    Value(values) =>
      for value in values {
        if value is Null {
          continue
        }
        let resource = parse_resource(page.uri, value)
        let uri = model_string(value, "@odata.id").value().unwrap_or("")
        ignore(model_string(value, "Id"))
        let resource = { ..resource, uri, }
        members.push((resource, decode(resource)))
      }
  }
  (members, next)
}

///|
// Records per-URI errors when reading a list of linked resources.
async fn[T] Client::append_typed_object(
  self : Client,
  path : String,
  decode : (Resource) -> T raise RedfishError,
  budget : ReadBudget,
  items : Array[T],
  failures : Map[String, Error],
) -> Unit {
  items.push(decode(self.read_resource(path, budget~))) catch {
    error => failures[path] = error
  }
}

///|
async fn[T] Client::read_typed_links(
  self : Client,
  paths : Array[String],
  decode : (Resource) -> T raise RedfishError,
) -> TypedCollection[T] {
  let items = []
  let failures : Map[String, Error] = Map([])
  let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
  @async.with_timeout(
    self.operation_timeout_ms,
    async fn() {
      if paths.length() > self.max_members {
        raise MemberLimit
      }
      for path in paths {
        self.append_typed_object(path, decode, budget, items, failures)
      }
    },
    error=OperationTimeout,
  ) catch {
    error => failures[""] = error
  }
  { items: if items.is_empty() { Null } else { Value(items) }, failures, }
}
