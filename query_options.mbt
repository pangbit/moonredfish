///|
pub type ExpandOption = String

///|
pub const ExpandNone : ExpandOption = ""

///|
pub const ExpandOptionAsterisk : ExpandOption = "*"

///|
pub const ExpandOptionTilde : ExpandOption = "~"

///|
pub const ExpandOptionPeriod : ExpandOption = "."

///|
pub struct Query {
  priv mut expand : ExpandOption
  priv mut expand_level : Int32
  priv mut expand_fallback : Bool
}

///|
pub struct QueryGroup {
  query_collection : Query
  query_resource : Query
}

///|
pub type QueryOption = (Query) -> Unit

///|
pub type QueryGroupOption = (QueryGroup) -> Unit

///|
fn Query::new() -> Query {
  { expand: ExpandNone, expand_level: 0, expand_fallback: false, }
}

///|
/// Creates zero-valued collection and resource query settings.
pub fn QueryGroup::new() -> QueryGroup {
  { query_collection: Query::new(), query_resource: Query::new(), }
}

///|
/// Returns a collection or resource option that sets $expand.
pub fn with_expand(value : ExpandOption) -> QueryOption {
  fn(query : Query) -> Unit { query.expand = value }
}

///|
/// Returns an option that enables or disables expand fallback on collection reads.
pub fn with_expand_fallback(enable : Bool) -> QueryOption {
  fn(query : Query) -> Unit { query.expand_fallback = enable }
}

///|
/// Returns an option that sets the expand level; only positive levels are emitted.
pub fn with_expand_level(level : Int32) -> QueryOption {
  fn(query : Query) -> Unit { query.expand_level = level }
}

///|
/// Applies options to the resource query in call order.
pub fn with_resource_query_opts(opts : Array[QueryOption]) -> QueryGroupOption {
  fn(group : QueryGroup) -> Unit {
    for opt in opts {
      opt(group.query_resource)
    }
  }
}

///|
/// Applies options to the collection query in call order.
pub fn with_collection_query_opts(
  opts : Array[QueryOption],
) -> QueryGroupOption {
  fn(group : QueryGroup) -> Unit {
    for opt in opts {
      opt(group.query_collection)
    }
  }
}

///|
/// Client-owned defaults applied before caller query options.
pub struct ClientSettings {
  default_query_options : Array[QueryGroupOption]
}

///|
pub fn Client::get_settings(self : Client) -> ClientSettings {
  { default_query_options: self.default_query_options, }
}

///|
/// Builds a query group with client defaults followed by caller options.
pub fn Client::build_query_group(
  self : Client,
  opts : Array[QueryGroupOption],
) -> QueryGroup {
  let group = QueryGroup::new()
  for opt in self.default_query_options {
    opt(group)
  }
  for opt in opts {
    opt(group)
  }
  group
}

///|
/// Builds the selected query string. ExpandNone emits no query; other values emit
/// $expand and an optional positive level. The pinned baseline always adds '?'
/// for nonempty expansion, including when the input already contains a query.
///
/// ```mbt check
/// test {
///   let client = @moonredfish.Client::new("https://bmc.example.invalid")
///   let query = client.build_query("/redfish/v1/Systems", true, [
///     @moonredfish.with_collection_query_opts([
///       @moonredfish.with_expand("*"),
///       @moonredfish.with_expand_level(2),
///     ]),
///   ])
///   assert_eq(query, "/redfish/v1/Systems?$expand=*($levels=2)")
///   let filter = @moonredfish.APIFilter::new()
///   filter.set_filter([@moonredfish.with_skip(2), @moonredfish.with_top(1)])
///   assert_eq(filter.to_string(), "?$skip=2&$top=1")
/// }
/// ```
pub fn Client::build_query(
  self : Client,
  url : String,
  collection : Bool,
  opts : Array[QueryGroupOption],
) -> String {
  let group = self.build_query_group(opts)
  let query = if collection {
    group.query_collection
  } else {
    group.query_resource
  }
  if query.expand == ExpandNone {
    return url
  }
  let mut options = "$expand=" + query.expand
  if query.expand_level > 0 {
    options = options + "($levels=" + query.expand_level.to_string() + ")"
  }
  url + "?" + options
}

///|
pub struct APIFilter {
  priv mut value : String
}

///|
pub type APIFilterOption = (APIFilter) -> Unit

///|
/// Creates an empty API filter.
pub fn APIFilter::new() -> APIFilter {
  { value: "", }
}

///|
/// Returns an option appending a signed $skip value.
pub fn with_skip(skip_num : Int32) -> APIFilterOption {
  fn(filter : APIFilter) -> Unit {
    filter.value = filter.value + "$skip=" + skip_num.to_string()
  }
}

///|
/// Returns an option appending a signed $top value.
pub fn with_top(top_num : Int32) -> APIFilterOption {
  fn(filter : APIFilter) -> Unit {
    filter.value = filter.value + "$top=" + top_num.to_string()
  }
}

///|
/// Rebuilds a filter from options with '&' separators.
pub fn APIFilter::set_filter(
  self : APIFilter,
  opts : Array[APIFilterOption],
) -> Unit {
  self.value = "?"
  for i, opt in opts {
    opt(self)
    if i < opts.length() - 1 {
      self.value = self.value + "&"
    }
  }
}

///|
/// Clears the filter to an empty string.
pub fn APIFilter::clear_filter(self : APIFilter) -> Unit {
  self.value = ""
}

///|
/// Returns the current filter string.
pub fn APIFilter::to_string(self : APIFilter) -> String {
  self.value
}
