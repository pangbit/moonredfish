///|
priv struct DriveObservation {
  text : String
  capture : String
}

///|
priv enum ArchiveRoleInventory {
  DeclarationMissing
  DeclarationNull
  DeclarationUnreadable
  Observed(Map[String, DriveObservation])
}

///|
async fn drive_observations(
  client : @moonredfish.Client,
  shelf_uri : String,
  archived~ : Bool = false,
  structured~ : Bool = false,
) -> ArchiveRoleInventory {
  let shelf = client.get(shelf_uri).storage()
  let links = match shelf.resource.json {
    { "Drives": Array(links), .. } => links
    { "Drives": Null, .. } => return DeclarationNull
    { "Drives": _, .. } => return DeclarationUnreadable
    _ => return DeclarationMissing
  }
  if structured && links.length() > 10000 {
    return DeclarationUnreadable
  }
  let members : Map[String, DriveObservation] = Map([])
  for link in links {
    guard link is { "@odata.id": String(uri), .. } else {
      if structured {
        return DeclarationUnreadable
      }
      fail("Missing drive URI in " + shelf_uri)
    }
    members[uri] = { text: "read not observed", capture: "read_not_observed", }
  }
  let drives = shelf.drives(client) catch {
    error => if structured { return DeclarationUnreadable } else { raise error }
  }
  for drive in drives.items.value().unwrap_or([]) {
    let text = if structured {
      "read"
    } else {
      let id = drive.resource.id.unwrap_or("(unreported)")
      let name = drive.resource.name.unwrap_or("(unreported)")
      if archived {
        "read, id=\{Json::string(id).stringify()} name=\{Json::string(name).stringify()}"
      } else {
        "read, id=\{id} name=\{name}"
      }
    }
    members[drive.resource.uri] = { text, capture: "read", }
  }
  for uri, error in drives.failures {
    if !members.contains(uri) {
      if structured {
        continue
      }
      raise error
    }
    members[uri] = observed_failure(error, archived~)
  }
  Observed(members)
}

///|
fn observed_failure(error : Error, archived~ : Bool) -> DriveObservation {
  match error {
    @moonredfish.HttpStatus(404) if archived =>
      { text: "not captured in this snapshot", capture: "not_captured", }
    @moonredfish.HttpStatus(code) =>
      { text: "HTTP " + code.to_string(), capture: "unreadable", }
    @moonredfish.DetailedHttpStatus(info) =>
      { text: "HTTP " + info.status.to_string(), capture: "unreadable", }
    _ => { text: "unreadable", capture: "unreadable", }
  }
}

///|
priv struct ArchiveDriveComparison {
  rows : Array[String]
  incomplete : Bool
}

///|
fn drive_capture_complete(members : Map[String, DriveObservation]) -> Bool {
  for _, item in members {
    if item.capture != "read" {
      return false
    }
  }
  true
}

///|
async fn compare_drives(
  before : @moonredfish.Client,
  after : @moonredfish.Client,
  shelf_uri : String,
) -> Array[String] {
  let result = compare_storage_drives(before, after, shelf_uri)
  result.rows
}

///|
async fn compare_storage_drives(
  before : @moonredfish.Client,
  after : @moonredfish.Client,
  shelf_uri : String,
  archived~ : Bool = false,
  structured~ : Bool = false,
) -> ArchiveDriveComparison {
  let earlier = drive_observations(before, shelf_uri, archived~, structured~)
  if structured {
    let later = drive_observations(after, shelf_uri, archived~, structured~)
    return structured_drive_diff("storage", shelf_uri, [
      structured_role_diff("storage_drive", earlier, later),
    ])
  }
  guard earlier is Observed(previous) else {
    return {
      rows: ["Earlier drive membership unavailable for " + shelf_uri],
      incomplete: true,
    }
  }
  guard drive_observations(after, shelf_uri, archived~) is Observed(current) else {
    return {
      rows: ["Later drive membership unavailable for " + shelf_uri],
      incomplete: true,
    }
  }
  {
    rows: compare_observations(previous, current),
    incomplete: !drive_capture_complete(previous) ||
    !drive_capture_complete(current),
  }
}

///|
fn compare_observations(
  previous : Map[String, DriveObservation],
  current : Map[String, DriveObservation],
) -> Array[String] {
  let rows = []
  for uri, observation in previous {
    if !current.contains(uri) {
      rows.push("\{uri} | no longer declared | previously \{observation.text}")
    }
  }
  for uri, observation in current {
    let change = match previous.get(uri) {
      None => "newly declared | " + observation.text
      Some(old) if old.text != observation.text =>
        "still declared | previously \{old.text} | now \{observation.text}"
      Some(_) => "still declared | " + observation.text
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
fn print_drive_rows(rows : Array[String]) -> Unit {
  for row in rows {
    println(row)
  }
}

///|
async fn run_drive_archives(
  earlier : String,
  later : String,
  uri : String,
  flags : ArrayView[String],
  usage : String,
  selected_volume~ : Bool = false,
) -> Unit {
  let mut structured = false
  let mut require_captured = false
  for flag in flags {
    match flag {
      "--json" if !structured => structured = true
      "--require-captured" if !require_captured => require_captured = true
      _ => fail(usage)
    }
  }
  let result = compare_archive_files(
    earlier,
    later,
    uri,
    selected_volume~,
    structured~,
  ) catch {
    ArchiveInputError(message) => fail(message)
    _ => fail("Could not compare the selected archives")
  }
  print_drive_rows(result.rows)
  if require_captured && result.incomplete {
    @env.exit(2)
  }
}

///|
async fn main {
  let usage = "usage: drive_snapshot_diff [--archives earlier.json later.json [--volume] /redfish/v1/... [--json] [--require-captured]]"
  match @env.args() {
    [_] => print_drive_rows(synthetic_comparison())
    [_, "--archives", earlier, later, "--volume", volume, .. flags] =>
      run_drive_archives(
        earlier,
        later,
        volume,
        flags,
        usage,
        selected_volume=true,
      )
    [_, "--archives", earlier, later, shelf, .. flags] =>
      run_drive_archives(earlier, later, shelf, flags, usage)
    _ => fail(usage)
  }
}
