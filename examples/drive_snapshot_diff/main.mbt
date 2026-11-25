///|
async fn drive_observations(
  client : @moonredfish.Client,
  shelf_uri : String,
  archived~ : Bool = false,
) -> Map[String, String]? {
  let shelf = client.get(shelf_uri).storage()
  guard shelf.resource.json is { "Drives": Array(links), .. } else {
    return None
  }
  let members : Map[String, String] = Map([])
  for link in links {
    guard link is { "@odata.id": String(uri), .. } else {
      fail("Missing drive URI in " + shelf_uri)
    }
    members[uri] = "read not observed"
  }
  let drives = shelf.drives(client)
  for drive in drives.items.value().unwrap_or([]) {
    let id = drive.resource.id.unwrap_or("(unreported)")
    let name = drive.resource.name.unwrap_or("(unreported)")
    members[drive.resource.uri] = if archived {
      "read, id=\{Json::string(id).stringify()} name=\{Json::string(name).stringify()}"
    } else {
      "read, id=\{id} name=\{name}"
    }
  }
  for uri, error in drives.failures {
    if !members.contains(uri) {
      raise error
    }
    members[uri] = match error {
      @moonredfish.HttpStatus(404) if archived =>
        "not captured in this snapshot"
      @moonredfish.HttpStatus(code) => "HTTP " + code.to_string()
      @moonredfish.DetailedHttpStatus(info) => "HTTP " + info.status.to_string()
      _ => "unreadable"
    }
  }
  Some(members)
}

///|
async fn compare_drives(
  before : @moonredfish.Client,
  after : @moonredfish.Client,
  shelf_uri : String,
  archived~ : Bool = false,
) -> Array[String] {
  guard drive_observations(before, shelf_uri, archived~) is Some(previous) else {
    return ["Earlier drive membership unavailable for " + shelf_uri]
  }
  guard drive_observations(after, shelf_uri, archived~) is Some(current) else {
    return ["Later drive membership unavailable for " + shelf_uri]
  }
  compare_observations(previous, current)
}

///|
fn compare_observations(
  previous : Map[String, String],
  current : Map[String, String],
) -> Array[String] {
  let rows = []
  for uri, observation in previous {
    if !current.contains(uri) {
      rows.push("\{uri} | no longer declared | previously \{observation}")
    }
  }
  for uri, observation in current {
    let change = match previous.get(uri) {
      None => "newly declared | " + observation
      Some(old) if old != observation =>
        "still declared | previously \{old} | now \{observation}"
      Some(_) => "still declared | " + observation
    }
    rows.push("\{uri} | \{change}")
  }
  rows.sort_by(String::lexical_compare)
  rows
}

///|
fn snapshot(
  shelf_uri : String,
  declared : Array[String],
  readable : Array[(String, String)],
) -> @moonredfish.Client raise @moonredfish.RedfishError {
  let links = declared.map(uri => ({ "@odata.id": Json::string(uri) } : Json))
  let resources : Map[String, Json] = Map([
    (shelf_uri, { "Drives": Json::array(links) }),
  ])
  for (uri, id) in readable {
    resources[uri] = {
      "@odata.id": Json::string(uri),
      "Id": Json::string(id),
      "Name": "Data disk",
    }
  }
  @moonredfish.Client::from_inventory(resources)
}

///|
async fn synthetic_comparison() -> Array[String] {
  let shelf = "/redfish/v1/Systems/node/Storage/shelf"
  let rack_a = "/redfish/v1/Chassis/A/Drives/"
  let old = rack_a + "1"
  let unreadable = rack_a + "2"
  let stable = rack_a + "3"
  let added = "/redfish/v1/Chassis/B/Drives/1"
  let before = snapshot(shelf, [old, unreadable, stable], [
    (old, "1"),
    (unreadable, "2"),
    (stable, "3"),
  ])
  let after = snapshot(shelf, [added, stable, unreadable], [
    (added, "1"),
    (stable, "3"),
    (old, "1"),
  ])
  compare_drives(before, after, shelf)
}

///|
async fn main {
  let rows = match @env.args() {
    [_] => synthetic_comparison()
    [_, "--archives", earlier, later, shelf] =>
      compare_archive_files(earlier, later, shelf) catch {
        ArchiveInputError(message) => fail(message)
        _ => fail("Could not compare the selected archives")
      }
    [_, "--archives", earlier, later, "--volume", volume] =>
      compare_archive_files(earlier, later, volume, selected_volume=true) catch {
        ArchiveInputError(message) => fail(message)
        _ => fail("Could not compare the selected archives")
      }
    _ =>
      fail(
        "usage: drive_snapshot_diff [--archives earlier.json later.json [--volume] /redfish/v1/...]",
      )
  }
  for row in rows {
    println(row)
  }
}
