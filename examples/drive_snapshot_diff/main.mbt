///|
async fn drive_observations(
  client : @moonredfish.Client,
  shelf_uri : String,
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
    members[drive.resource.uri] = "read, id=\{id} name=\{name}"
  }
  for uri, error in drives.failures {
    if !members.contains(uri) {
      raise error
    }
    members[uri] = match error {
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
) -> Array[String] {
  guard drive_observations(before, shelf_uri) is Some(previous) else {
    return ["Earlier drive membership unavailable for " + shelf_uri]
  }
  guard drive_observations(after, shelf_uri) is Some(current) else {
    return ["Later drive membership unavailable for " + shelf_uri]
  }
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
async fn main {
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
  for row in compare_drives(before, after, shelf) {
    println(row)
  }
}
