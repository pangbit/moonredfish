///|
fn flag(field : @moonredfish.Field[Bool]) -> String {
  match field {
    Value(value) => value.to_string()
    Missing => "not reported"
    Null => "null"
  }
}

///|
fn resource_name(resource : @moonredfish.Resource) -> String {
  match resource.name {
    Some(name) => Json::string(name).stringify()
    None => "not reported"
  }
}

///|
async fn print_firmware_archive(path : String) -> Unit {
  let archive = @snapshot_archive.load(path, "firmware inventory")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  guard client.update_service(client.service_root()) is Value(update) else {
    fail("The archived service root has no UpdateService link")
  }
  let inventory = client.list_firmware_inventory(update)
  if inventory.collection_error() is Some(error) {
    println(error.to_string())
  }
  for image in inventory.items.value().unwrap_or([]) {
    println(
      "Firmware \{image.resource.uri} name=\{resource_name(image.resource)} version=\{text(image.version)}",
    )
    println("  active=\{flag(image.active())} staged=\{flag(image.staged())}")
    match image.related_item_links() {
      Missing => println("  RelatedItem: not reported")
      Null => println("  RelatedItem: null")
      Value([]) => println("  RelatedItem: []")
      Value(_) => {
        let targets = image.related_item(client)
        for target in targets.items.value().unwrap_or([]) {
          println("  RelatedItem \{target.uri} name=\{resource_name(target)}")
        }
        let failed = targets.failures.keys().to_array()
        failed.sort_by(String::lexical_compare)
        for uri in failed {
          let detail = match targets.failures.get(uri) {
            Some(@moonredfish.HttpStatus(404)) if !archive.resources.contains(
                uri,
              ) => "not captured (HTTP 404)"
            Some(@moonredfish.HttpStatus(code)) =>
              "read incomplete (HTTP \{code})"
            _ => "unreadable"
          }
          println("  RelatedItem \{uri} | \{detail}")
        }
      }
    }
  }
}
