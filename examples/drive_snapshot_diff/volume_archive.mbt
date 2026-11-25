///|
priv enum VolumeDriveRole {
  Member
  DedicatedSpare
}

///|
fn VolumeDriveRole::property(self : VolumeDriveRole) -> String {
  match self {
    Member => "Drives"
    DedicatedSpare => "DedicatedSpareDrives"
  }
}

///|
fn VolumeDriveRole::label(self : VolumeDriveRole) -> String {
  match self {
    Member => "Member drive"
    DedicatedSpare => "Dedicated spare"
  }
}

///|
fn VolumeDriveRole::key(self : VolumeDriveRole) -> String {
  match self {
    Member => "member"
    DedicatedSpare => "dedicated_spare"
  }
}

///|
fn archive_volume_path(uri : String) -> Bool {
  guard uri.length() <= 512 &&
    !uri.contains("?") &&
    !uri.iter().any(c => c > '~') else {
    return false
  }
  ignore(@moonredfish.parse_resource(uri, Json::empty_object())) catch {
    _ => return false
  }
  true
}

///|
async fn volume_role_inventory(
  client : @moonredfish.Client,
  volume : @moonredfish.Resource,
  role : VolumeDriveRole,
) -> ArchiveRoleInventory {
  let links = match volume.json {
    { "Links": Object(roles), .. } =>
      match roles.get(role.property()) {
        None => return DeclarationMissing
        Some(Null) => return DeclarationNull
        Some(Array(links)) => links
        _ => return DeclarationUnreadable
      }
    { "Links": Null, .. } => return DeclarationNull
    { "Links": _, .. } => return DeclarationUnreadable
    _ => return DeclarationMissing
  }
  // Match the current snapshot client member limit before making a report map.
  guard links.length() <= 10000 else { return DeclarationUnreadable }
  let members : Map[String, DriveObservation] = Map([])
  let paths = []
  for link in links {
    guard link is { "@odata.id": String(uri), .. } && archive_volume_path(uri) else {
      return DeclarationUnreadable
    }
    paths.push(uri)
    members[uri] = { text: "read not observed", capture: "read_not_observed", }
  }
  // The role array belongs to the already fetched volume. Do not require the
  // unrelated legacy Double volume geometry to decode before following it.
  let result = client.get_objects(paths, @moonredfish.Resource::drive)
  for drive in result.items.value().unwrap_or([]) {
    members[drive.resource.uri] = { text: "read", capture: "read", }
  }
  for uri, error in result.failures {
    if members.contains(uri) {
      members[uri] = observed_failure(error, archived=true)
    }
  }
  Observed(members)
}

///|
fn role_unavailable(inventory : ArchiveRoleInventory, side : String) -> String? {
  match inventory {
    DeclarationMissing | DeclarationNull =>
      Some(side + " role not declared in this archive")
    DeclarationUnreadable => Some(side + " role declarations unreadable")
    Observed(_) => None
  }
}

///|
async fn compare_volume_roles(
  before : @moonredfish.Client,
  after : @moonredfish.Client,
  uri : String,
  structured~ : Bool = false,
) -> ArchiveDriveComparison {
  let earlier = before.get(uri)
  let later = after.get(uri)
  let rows = ["Volume " + uri]
  let scopes = []
  let mut incomplete = false
  for role in [Member, DedicatedSpare] {
    let label = role.label()
    let previous = volume_role_inventory(before, earlier, role)
    let current = volume_role_inventory(after, later, role)
    if structured {
      scopes.push(structured_role_diff(role.key(), previous, current))
      continue
    }
    match (previous, current) {
      (Observed(previous), Observed(current)) => {
        if !drive_capture_complete(previous) || !drive_capture_complete(current) {
          incomplete = true
        }
        if previous.is_empty() && current.is_empty() {
          rows.push(label + " | no drives declared in either archive")
        }
        for row in compare_observations(previous, current) {
          rows.push(label + " | " + row)
        }
      }
      _ => {
        incomplete = true
        if role_unavailable(previous, "Earlier") is Some(message) {
          rows.push(label + " | " + message)
        }
        if role_unavailable(current, "Later") is Some(message) {
          rows.push(label + " | " + message)
        }
      }
    }
  }
  if structured {
    structured_drive_diff("volume", uri, scopes)
  } else {
    { rows, incomplete, }
  }
}
