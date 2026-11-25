///|
priv suberror ArchiveInputError {
  ArchiveInputError(String)
}

///|
async fn load_drive_archive(
  path : String,
  label : String,
) -> @snapshot_archive.SnapshotArchive {
  @snapshot_archive.load(path, label) catch {
    @snapshot_archive.InputError(message) => raise ArchiveInputError(message)
    _ => raise ArchiveInputError(label + " archive could not be read")
  }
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
