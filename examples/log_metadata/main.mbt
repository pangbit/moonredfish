///|
fn[T] reported(
  read : () -> @moonredfish.Field[T] raise @moonredfish.RedfishError,
  render : (T) -> String,
) -> String {
  let field = read() catch { _ => return "unreadable" }
  match field {
    Missing => "not reported"
    Null => "null"
    Value(value) => render(value)
  }
}

///|
fn quoted(value : String) -> String {
  Json::string(value).stringify()
}

///|
fn print_entry(entry : @moonredfish.LogEntry) -> Unit {
  let created = reported(() => entry.created, quoted)
  let event_time = reported(() => entry.event_timestamp(), quoted)
  let generator = reported(() => entry.generator_id(), quoted)
  let sensor = reported(() => entry.sensor_number(), n => n.to_string())
  let origin = reported(() => entry.origin_of_condition().uri, quoted)
  println("LogEntry " + entry.resource.uri)
  println("  Created=\{created} EventTimestamp=\{event_time}")
  println("  GeneratorId=\{generator} SensorNumber=\{sensor}")
  println("  Links.OriginOfCondition=\{origin}")
}

///|
async fn main {
  guard @env.args() is [_, archive_path, service_uri] else {
    fail("usage: log_metadata ARCHIVE LOG_SERVICE_URI")
  }
  let archive = @snapshot_archive.load(archive_path, "log metadata")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let service = client.get(service_uri).log_service()
  let entries = service.entries(client)
  let rows = entries.items.value().unwrap_or([])
  for entry in rows {
    print_entry(entry)
  }
  if entries.collection_error() is Some(error) {
    println(error.to_string())
  } else if rows.is_empty() {
    println("No log entries returned.")
  }
}
