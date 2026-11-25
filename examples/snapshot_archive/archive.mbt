///|
pub struct SnapshotArchive {
  service : String
  resources : Map[String, Json]
}

///|
pub suberror InputError {
  InputError(String)
}

///|
async fn read_archive_file(path : String, label : String) -> Bytes {
  @async.with_timeout(5000, async fn() {
    guard @fs.kind(path, follow_symlink=false) is Regular else {
      raise InputError(label + " archive must be a regular file")
    }
    let file = @fs.open(path, mode=ReadOnly, create_mode=OpenExisting)
    defer file.close()
    guard file.kind() is Regular else {
      raise InputError(label + " archive must be a regular file")
    }
    let size = file.size()
    guard size > 0L && size <= 16777216L else {
      raise InputError(label + " archive must be nonempty and at most 16 MiB")
    }
    let bytes = file.read_exactly_at(size.to_int(), position=0L)
    guard file.size() == size else {
      raise InputError(label + " archive changed size during the read")
    }
    bytes
  }) catch {
    InputError(_) as error => raise error
    _ => raise InputError(label + " archive could not be read")
  }
}

///|
pub async fn load(path : String, label : String) -> SnapshotArchive {
  let bytes = read_archive_file(path, label)
  let json = @json.parse(
    @utf8.decode(bytes),
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    _ => raise InputError(label + " archive is not valid unique-key UTF-8 JSON")
  }
  guard json
    is { "service": String(service), "resources": Object(resources), .. } &&
    !service.trim().is_empty() &&
    service.length() <= 128 else {
    raise InputError(
      label + " archive requires a service label and a resources object",
    )
  }
  for _, resource in resources {
    guard resource is Object(_) else {
      raise InputError(label + " archive resource payloads must be objects")
    }
  }
  { service, resources, }
}

///|
/// Prepares saved bodies for the SDK's replay client. Keep a captured error
/// distinct from an absent route without inventing an HTTP status.
pub fn SnapshotArchive::replay_resources(
  self : SnapshotArchive,
) -> Map[String, Json] {
  let resources = Map([])
  for uri, body in self.resources {
    if body is Object(fields) &&
      fields.length() == 1 &&
      body is { "error": { "code": String(_), "message": String(_), .. }, .. } {
      // Use an unreadable resource of the same serialized UTF-8 length. The
      // replay reader still accounts for the body but sees no error text.
      let length = @utf8.encode(body.stringify()).length()
      resources[uri] = Json::string(" ".repeat(length - 2))
    } else {
      resources[uri] = body
    }
  }
  resources
}
