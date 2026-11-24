///|
/// A permissive Redfish link string. Nonempty @odata.id wins, otherwise href.
pub struct Link {
  priv value : String
}

///|
/// Decodes a link with GoFish's Link rules. Malformed shapes yield an empty link.
///
/// ```mbt check
/// test {
///   let link = @moonredfish.Link::from_json({
///     "@odata.id": "/redfish/v1/Systems/1",
///   })
///   assert_eq(link.to_string(), "/redfish/v1/Systems/1")
///   assert_eq(@moonredfish.Link::from_json(null).to_string(), "")
/// }
/// ```
pub fn Link::from_json(value : Json) -> Link {
  let uri = optional_string(value, "@odata.id").unwrap_or("")
  {
    value: if uri == "" {
      optional_string(value, "href").unwrap_or("")
    } else {
      uri
    },
  }
}

///|
/// Returns the link string without validating it as a request target.
pub fn Link::to_string(self : Link) -> String {
  self.value
}

///|
/// An ordered list of links; Null represents a Go nil slice.
pub type Links = Field[Array[Link]]

///|
/// Returns link strings in source order, preserving duplicates and empty entries.
pub fn Links::to_strings(self : Links) -> Field[Array[String]] {
  match self {
    Missing | Null => Null
    Value(items) => Value(items.map(Link::to_string))
  }
}

///|
/// Collection links and counts. Missing or null counts use the Go zero value.
pub struct LinksCollection {
  odata_count : Int64
  count : Int64
  members : Links
}

///|
/// Decodes collection links. Link-level type errors are ignored, while an invalid
/// collection object, count or Members array is rejected.
///
/// ```mbt check
/// test {
///   let collection = @moonredfish.LinksCollection::from_json({
///     "@odata.count": 2,
///     "Members": [{ "@odata.id": "/redfish/v1/Systems/1" }, null],
///   })
///   assert_eq(collection.odata_count, 2L)
///   assert_eq(
///     collection.to_strings().value(),
///     Some(["/redfish/v1/Systems/1", ""]),
///   )
/// }
/// ```
pub fn LinksCollection::from_json(
  value : Json,
) -> LinksCollection raise RedfishError {
  {
    odata_count: read_field(value, "@odata.count", model_integer)
    .value()
    .unwrap_or(0L),
    count: read_field(value, "Members@odata.count", model_integer)
    .value()
    .unwrap_or(0L),
    members: match read_field(value, "Members", typed_collection_array) {
      Missing | Null => Null
      Value(items) => Value(items.map(Link::from_json))
    },
  }
}

///|
/// Returns member link strings in source order.
pub fn LinksCollection::to_strings(
  self : LinksCollection,
) -> Field[Array[String]] {
  self.members.to_strings()
}
