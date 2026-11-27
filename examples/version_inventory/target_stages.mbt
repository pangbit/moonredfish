///|
fn index_target_declaration(
  declarations : Map[String, Json],
  by_target : Map[String, Array[String]],
  name : String,
  field : @moonredfish.Field[Array[String]],
) -> Unit {
  match field {
    Missing => ()
    Null => declarations[name] = Json::null()
    Value(keys) => {
      declarations[name] = @json.to_json(keys)
      for key in keys {
        let reported = by_target.get_or_init(key, () => [])
        if !reported.contains(name) {
          reported.push(name)
        }
      }
    }
  }
}

///|
fn target_stages_json(
  resources : Map[String, Json],
  key : String,
) -> Json raise {
  guard resources.get(key) is Some(body) else {
    fail("image missing from archive")
  }
  guard !(body is { "error": Object(_), .. }) else {
    fail("image has a saved error response")
  }
  let resource = @moonredfish.parse_resource(key, body)
  guard resource.resource_type is Some(kind) &&
    kind.has_prefix("#SoftwareInventory.") &&
    kind.has_suffix(".SoftwareInventory") else {
    fail("expected a saved SoftwareInventory record with @odata.type")
  }
  let image = resource.software_inventory()
  let flags = Map([])
  for (name, field) in [("Active", image.active()), ("Staged", image.staged())] {
    match field {
      Missing => ()
      Null => flags[name] = Json::null()
      Value(value) => flags[name] = Json::boolean(value)
    }
  }
  let declarations = Map([])
  let by_target = Map([])
  index_target_declaration(
    declarations,
    by_target,
    "ActiveTargets",
    image.active_target_uris(),
  )
  index_target_declaration(
    declarations,
    by_target,
    "StagedTargets",
    image.staged_target_uris(),
  )
  index_target_declaration(
    declarations,
    by_target,
    "RelatedItem",
    image.related_item_links(),
  )
  {
    "schema_version": 1,
    "image": Json::string(key),
    "image_flags": Json::object(flags),
    "declarations": Json::object(declarations),
    "by_target": @json.to_json(by_target),
  }
}
