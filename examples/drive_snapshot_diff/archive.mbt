///|
priv struct DriveArchive {
  service : String
  resources : Map[String, Json]
}

///|
priv suberror ArchiveInputError {
  ArchiveInputError(String)
}

///|
async fn read_archive_file(path : String, label : String) -> Bytes {
  @async.with_timeout(5000, async fn() {
    guard @fs.kind(path, follow_symlink=false) is Regular else {
      raise ArchiveInputError(label + " archive must be a regular file")
    }
    let file = @fs.open(path, mode=ReadOnly, create_mode=OpenExisting)
    defer file.close()
    guard file.kind() is Regular else {
      raise ArchiveInputError(label + " archive must be a regular file")
    }
    let size = file.size()
    guard size > 0L && size <= 16777216L else {
      raise ArchiveInputError(
        label + " archive must be nonempty and at most 16 MiB",
      )
    }
    let bytes = file.read_exactly_at(size.to_int(), position=0L)
    guard file.size() == size else {
      raise ArchiveInputError(label + " archive changed size during the read")
    }
    bytes
  }) catch {
    ArchiveInputError(_) as error => raise error
    _ => raise ArchiveInputError(label + " archive could not be read")
  }
}

///|
async fn load_drive_archive(path : String, label : String) -> DriveArchive {
  let bytes = read_archive_file(path, label)
  let json = @json.parse(
    @utf8.decode(bytes),
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    _ =>
      raise ArchiveInputError(
        label + " archive is not valid unique-key UTF-8 JSON",
      )
  }
  guard json
    is { "service": String(service), "resources": Object(resources), .. } &&
    !service.trim().is_empty() &&
    service.length() <= 128 else {
    raise ArchiveInputError(
      label + " archive requires a service label and a resources object",
    )
  }
  for _, resource in resources {
    guard resource is Object(_) else {
      raise ArchiveInputError(
        label + " archive resource payloads must be objects",
      )
    }
  }
  { service, resources, }
}

///|
async fn compare_archive_files(
  earlier_path : String,
  later_path : String,
  shelf : String,
) -> Array[String] {
  ignore(@moonredfish.parse_resource(shelf, Json::empty_object())) catch {
    _ =>
      raise ArchiveInputError(
        "Storage URI must be an origin-relative Redfish path",
      )
  }
  let earlier = load_drive_archive(earlier_path, "Earlier")
  let later = load_drive_archive(later_path, "Later")
  guard earlier.service == later.service else {
    raise ArchiveInputError("Archive service labels differ")
  }
  guard earlier.resources.contains(shelf) else {
    raise ArchiveInputError(
      "Earlier archive does not contain the selected Storage resource",
    )
  }
  guard later.resources.contains(shelf) else {
    raise ArchiveInputError(
      "Later archive does not contain the selected Storage resource",
    )
  }
  let before = @moonredfish.Client::from_inventory(earlier.resources) catch {
    _ =>
      raise ArchiveInputError("Earlier archive contains an invalid Redfish URI")
  }
  let after = @moonredfish.Client::from_inventory(later.resources) catch {
    _ =>
      raise ArchiveInputError("Later archive contains an invalid Redfish URI")
  }
  compare_drives(before, after, shelf, archived=true) catch {
    _ =>
      raise ArchiveInputError(
        "Archives could not supply the selected Storage drive declarations",
      )
  }
}
