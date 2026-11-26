///|
fn reported(field : @moonredfish.Field[String]) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(text) => Json::string(text).stringify()
  }
}

///|
fn status_text(status : @moonredfish.Field[@moonredfish.Health]) -> String {
  match status {
    Missing => "status=not reported"
    Null => "status=null"
    Value(s) =>
      "state=\{reported(s.state)} health=\{reported(s.health)} rollup=\{reported(s.health_rollup)}"
  }
}

///|
fn[T] show_records(
  kind : String,
  records : @moonredfish.TypedCollection[T],
  archive : @snapshot_archive.SnapshotArchive,
  identify : (T) -> (String, @moonredfish.Field[@moonredfish.Health]),
) -> Unit {
  let items = records.items.value().unwrap_or([])
  for item in items {
    let (uri, status) = identify(item)
    println("\{kind} \{uri} | \{status_text(status)}")
  }
  let failed = records.failures.keys().to_array()
  failed.sort_by(String::lexical_compare)
  for uri in failed {
    let detail = match records.failures.get(uri) {
      Some(@moonredfish.HttpStatus(404)) if !archive.resources.contains(uri) =>
        "not captured"
      Some(@moonredfish.HttpStatus(code)) => "read incomplete (HTTP \{code})"
      _ => "unreadable"
    }
    println("\{kind} \{uri} | \{detail}")
  }
  if items.is_empty() && failed.is_empty() {
    println("\{kind} | no records returned")
  }
}

///|
async fn main {
  guard @env.args() is [_, path, service_uri, group_uri] else {
    fail("usage: storage_health ARCHIVE SERVICE_URI STORAGE_GROUP_URI")
  }
  let archive = @snapshot_archive.load(path, "storage health")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let service = client.get_storage_service(service_uri)
  println(
    "StorageService \{service.resource.uri} | \{status_text(service.status)}",
  )
  let groups = service.storage_groups(client)
  show_records("StorageGroup", groups, archive, g => (g.resource.uri, g.status))
  show_records(
    "ConsistencyGroup",
    service.consistency_groups(client),
    archive,
    g => (g.resource.uri, g.status),
  )
  show_records("Connection", service.connections(client), archive, c => {
    (c.uri, c.status)
  })
  show_records("Endpoint", service.endpoints(client), archive, e => {
    (e.uri, e.status)
  })
  for group in groups.items.value().unwrap_or([]) {
    if group.resource.uri == group_uri {
      println("Volumes declared by \{group_uri}")
      match group.volume_uris() {
        Missing => println("Volumes | not reported")
        Null => println("Volumes | null")
        Value([]) => println("Volumes | empty")
        Value(_) =>
          show_records("Volume", group.volumes(client), archive, v => {
            (v.resource.uri, v.status)
          })
      }
      return
    }
  }
  fail("Selected storage group was not returned by this service: " + group_uri)
}
