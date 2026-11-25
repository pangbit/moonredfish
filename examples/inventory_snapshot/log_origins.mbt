///|
#derive(Eq)
priv struct ComponentMatch {
  via : String
  observation : String
  declaring_systems : Array[String]
}

///|
priv struct InventoryContext {
  uri : String
  declaring_systems : Array[String]
  by_component : Map[String, Array[ComponentMatch]]
}

///|
fn InventoryContext::record(
  self : InventoryContext,
  uri : String,
  observation : String,
) -> Unit {
  if uri != "" {
    let matches = self.by_component.get_or_init(uri, () => [])
    let item = {
      via: self.uri,
      observation,
      declaring_systems: self.declaring_systems,
    }
    if !matches.contains(item) {
      matches.push(item)
    }
  }
}

///|
fn inventory_error(error : Error) -> String {
  match error {
    @moonredfish.HttpStatus(code) => "HTTP " + code.to_string()
    @moonredfish.DetailedHttpStatus(info) => "HTTP " + info.status.to_string()
    _ => "unreadable"
  }
}

///|
fn[T] InventoryContext::members(
  self : InventoryContext,
  inventory : @moonredfish.TypedCollection[T],
  source : (T) -> @moonredfish.Resource?,
  error_prefix~ : String = "",
) -> Array[T] {
  let items = readable(inventory, error_prefix~)
  for item in items {
    if source(item) is Some(resource) {
      self.record(resource.uri, "read")
    }
  }
  for uri, error in inventory.failures {
    self.record(uri, inventory_error(error))
  }
  items
}

///|
fn print_origin(
  entry : @moonredfish.LogEntry,
  components : Map[String, Array[ComponentMatch]],
) -> Unit {
  let origin = entry.origin_of_condition() catch {
    _ => {
      println("      unreadable origin metadata")
      return
    }
  }
  if origin.unavailable is Value(true) {
    println("      origin=\{reported(origin.uri)} (reported unavailable)")
    return
  }
  match origin.uri {
    Missing => println("      origin not reported")
    Null => println("      origin null")
    Value(uri) => {
      println("      origin=" + uri)
      match components.get(uri) {
        None => println("        no match in this inventory")
        Some(matches) =>
          for item in matches {
            println("        snapshot=\{item.observation} via \{item.via}")
            for system in item.declaring_systems {
              println("          system declaring this chassis " + system)
            }
          }
      }
    }
  }
}

///|
fn print_history(
  entry : @moonredfish.LogEntry,
  by_uri : Map[String, @moonredfish.LogEntry],
  unreadable : Map[String, Error],
) -> Unit {
  let resolution = if entry.severity is Value("OK") {
    "ignored for OK severity"
  } else {
    reported(entry.resolved()) catch {
      _ => "unreadable"
    }
  }
  println("      resolved=" + resolution)
  let links = entry.related_log_entry_links() catch {
    _ => {
      println("      unreadable related log links")
      return
    }
  }
  match links {
    Missing => println("      related logs not reported")
    Null => println("      related logs null")
    Value([]) => println("      no declared related logs")
    Value(uris) =>
      for uri in uris {
        let description = match (by_uri.get(uri), unreadable.get(uri)) {
          (Some(other), _) =>
            "created=\{reported(other.created)} \{reported(other.message)}"
          (None, Some(error)) => inventory_error(error)
          (None, None) => "outside this log snapshot"
        }
        println("      related=\{uri} \{description}")
      }
  }
}
