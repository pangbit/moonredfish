///|
/// Successful keys and per-URI failures can coexist, as with GoFish CollectionError.
/// Null items represent a Go nil slice, including an empty collection.
pub type KeyCollection = TypedCollection[Key]

///|
/// Follows the advertised ManagerAccount.Keys link; absent/empty links return nil.
/// Does not generate, install or use a key. The account is already fetched.
///
/// ```mbt check
/// test {
///   let read_keys = async fn(
///     client : @moonredfish.Client,
///     account : @moonredfish.Resource,
///   ) {
///     let result = client.account_keys(account)
///     ignore(result.items)
///     ignore(result.failures)
///   }
///   ignore(read_keys)
/// }
/// ```
pub async fn Client::account_keys(
  self : Client,
  account : Resource,
) -> KeyCollection {
  let path = match account.json {
    { "Keys": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_keys(path)
}

///|
/// Reads Key collection pages, then resolves members in service order.
/// Duplicates are retained; inline members with Id need no GET. Missing/null
/// members and empty collections yield nil. Successful items survive page or
/// member errors, available in failures (page failures use the initial URI).
/// Existing path, response, page, member and operation limits still apply.
pub async fn Client::list_referenced_keys(
  self : Client,
  path : String,
) -> KeyCollection {
  self.read_typed_collection(
    path,
    Resource::key,
    inline_error="inline Key reports extended error information",
  )
}

///|
// GoFish Link prefers @odata.id, with href as a fallback; it ignores other data.
fn collection_link(value : Json) -> String {
  Link::from_json(value).to_string()
}
