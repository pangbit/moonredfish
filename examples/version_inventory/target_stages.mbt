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
fn image_target_lists(
  image : @moonredfish.SoftwareInventory,
) -> Array[(String, @moonredfish.Field[Array[String]])] raise {
  [
    ("ActiveTargets", image.active_target_uris()),
    ("StagedTargets", image.staged_target_uris()),
    ("RelatedItem", image.related_item_links()),
  ]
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
  for (name, field) in image_target_lists(image) {
    index_target_declaration(declarations, by_target, name, field)
  }
  {
    "schema_version": 1,
    "image": Json::string(key),
    "image_flags": Json::object(flags),
    "declarations": Json::object(declarations),
    "by_target": @json.to_json(by_target),
  }
}

///|
fn images_for_target_json(
  resources : Map[String, Json],
  target : String,
) -> Json raise {
  // Validate the supplied key using the same path rules as the saved links.
  ignore(@moonredfish.parse_resource(target, Json::empty_object()))
  let by_image : Map[String, Array[String]] = Map([])
  let image_type = re"^#SoftwareInventory[.](v[0-9]+_[0-9]+_[0-9]+[.])?SoftwareInventory$"
  for key, body in resources {
    guard body is { "@odata.type": String(kind), .. } &&
      image_type.execute(kind) is Some(_) &&
      !(body is { "error": Object(_), .. }) else {
      continue
    }
    let image = @moonredfish.parse_resource(key, body).software_inventory()
    for (name, field) in image_target_lists(image) {
      if field is Value(keys) && keys.contains(target) {
        by_image.get_or_init(key, () => []).push(name)
      }
    }
  }
  {
    "schema_version": 1,
    "target": Json::string(target),
    "by_image": @json.to_json(by_image),
  }
}
