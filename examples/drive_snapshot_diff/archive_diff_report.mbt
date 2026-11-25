///|
fn archive_report_path(uri : String) -> String? {
  let end = uri.find("?").unwrap_or(uri.length())
  guard end <= 512 else { return None }
  let path = uri[:end].to_owned()
  if archive_volume_path(path) {
    Some(path)
  } else {
    None
  }
}

///|
fn archive_report_location(path : String?) -> Json {
  match path {
    Some(path) => Json::string(path)
    None => @json.null
  }
}

///|
fn archive_declaration(inventory : ArchiveRoleInventory) -> Json {
  Json::string(
    match inventory {
      DeclarationMissing => "missing"
      DeclarationNull => "null"
      DeclarationUnreadable => "unreadable"
      Observed(_) => "array"
    },
  )
}

///|
fn archive_comparison_side(item : DriveObservation?) -> Json {
  match item {
    Some(observation) =>
      { "declared": true, "capture": Json::string(observation.capture) }
    None => { "declared": false, "capture": "not_applicable" }
  }
}

///|
fn capture_read(item : DriveObservation?) -> Bool {
  if item is Some(observation) {
    observation.capture == "read"
  } else {
    true
  }
}

///|
priv struct StructuredRoleComparison {
  json : Json
  incomplete : Bool
}

///|
fn structured_role_diff(
  role : String,
  earlier : ArchiveRoleInventory,
  later : ArchiveRoleInventory,
) -> StructuredRoleComparison {
  let comparable = (earlier, later) is (Observed(_), Observed(_))
  let mut incomplete = !comparable
  let records : Array[Json] = []
  let mut truncated = false
  if (earlier, later) is (Observed(previous), Observed(current)) {
    let uris = previous.keys().to_array()
    for uri, _ in current {
      if !previous.contains(uri) {
        uris.push(uri)
      }
    }
    uris.sort_by(String::lexical_compare)
    let path_counts : Map[String, Int32] = Map([])
    for uri in uris {
      if archive_report_path(uri) is Some(path) {
        path_counts[path] = path_counts.get(path).unwrap_or(0) + 1
      }
    }
    for uri in uris {
      if records.length() >= 10000 {
        truncated = true
        incomplete = true
        break
      }
      let old = previous.get(uri)
      let now = current.get(uri)
      let membership = match (old, now) {
        (Some(_), None) => "no_longer_declared"
        (None, Some(_)) => "newly_declared"
        _ => "still_declared"
      }
      let path = match archive_report_path(uri) {
        Some(path) if path_counts.get(path) == Some(1) => Some(path)
        _ => None
      }
      if path is None || !capture_read(old) || !capture_read(now) {
        incomplete = true
      }
      records.push({
        "uri": archive_report_location(path),
        "membership": Json::string(membership),
        "earlier": archive_comparison_side(old),
        "later": archive_comparison_side(now),
      })
    }
  }
  {
    json: {
      "role": Json::string(role),
      "earlier_declaration": archive_declaration(earlier),
      "later_declaration": archive_declaration(later),
      "incomplete": Json::boolean(incomplete),
      "truncated": Json::boolean(truncated),
      "drives": Json::array(records),
    },
    incomplete,
  }
}

///|
fn structured_drive_diff(
  kind : String,
  uri : String,
  roles : Array[StructuredRoleComparison],
) -> ArchiveDriveComparison {
  let summary : Json = {
    "schema_version": 1,
    "scope": "archived_drive_declarations",
    "target_kind": Json::string(kind),
    "target_uri": archive_report_location(archive_report_path(uri)),
    "roles": Json::array(roles.map(role => role.json)),
  }
  {
    rows: [summary.stringify()],
    incomplete: roles.iter().any(role => role.incomplete),
  }
}
