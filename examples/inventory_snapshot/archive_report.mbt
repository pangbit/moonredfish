///|
priv struct ArchiveReport {
  json : Bool
  records : Array[Json]
  mut incomplete : Bool
  mut truncated : Bool
}

///|
fn ArchiveReport::section(self : ArchiveReport, headline : String) -> Unit {
  if !self.json {
    println(headline)
  }
}

///|
fn ArchiveReport::row(
  self : ArchiveReport,
  text : String,
  record : Json,
) -> Unit {
  if self.json {
    if self.records.length() < 10000 {
      self.records.push(record)
    } else {
      self.truncated = true
      self.incomplete = true
    }
  } else {
    println(text)
  }
}

///|
fn ArchiveReport::finish(self : ArchiveReport) -> Unit {
  if self.json {
    let summary : Json = {
      "schema_version": 1,
      "scope": "declared_archived_inventory",
      "incomplete": Json::boolean(self.incomplete),
      "truncated": Json::boolean(self.truncated),
      "records": Json::array(self.records),
    }
    println(summary.stringify())
  }
}

///|
fn archive_location(path : String) -> Json {
  if path == "(unavailable URI)" {
    @json.null
  } else {
    Json::string(path)
  }
}

///|
priv struct ArchiveScope {
  kind : String
  owner : String
}

///|
fn ArchiveScope::text(self : ArchiveScope) -> String {
  "\{self.kind} under \{self.owner}"
}

///|
fn ArchiveReport::diagnostic(
  self : ArchiveReport,
  scope : ArchiveScope,
  text : String,
  location : String,
  reason : String,
  uri~ : String = "(unavailable URI)",
  page~ : Int32? = None,
) -> Unit {
  if reason != "not_declared" {
    self.incomplete = true
  }
  let record : Json = {
    "record": "diagnostic",
    "scope": Json::string(scope.kind.to_lower().replace_all(old=" ", new="_")),
    "owner_uri": archive_location(scope.owner),
    "location": Json::string(location),
    "reason": Json::string(reason),
    "uri": archive_location(uri),
  }
  if record is Object(fields) && page is Some(page) {
    fields["page_number"] = @json.to_json(page)
  }
  self.row(text, record)
}

///|
priv struct ArchiveField {
  text : String
  json : Json
}

///|
fn archive_field_state(text : String, state : String) -> ArchiveField {
  { text, json: { "state": Json::string(state) }, }
}

///|
fn[T : Show] archive_field(
  field : @moonredfish.Field[T],
  encode : (T) -> Json,
) -> ArchiveField {
  match field {
    Value(value) =>
      {
        text: value.to_string(),
        json: { "state": "value", "value": encode(value) },
      }
    Missing => archive_field_state("not reported", "missing")
    Null => archive_field_state("null", "null")
  }
}

///|
fn ArchiveReport::unreadable_field(self : ArchiveReport) -> ArchiveField {
  self.incomplete = true
  archive_field_state("unreadable", "unreadable")
}

///|
fn archive_bytes(field : @moonredfish.Field[Int64]) -> ArchiveField {
  // Decimal strings keep exact byte counts even for JSON consumers using Double.
  archive_field(field, value => Json::string(value.to_string()))
}
