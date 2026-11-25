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
  uri : String,
  selected_volume~ : Bool = false,
  structured~ : Bool = false,
) -> ArchiveDriveComparison {
  let kind = if selected_volume { "Volume" } else { "Storage" }
  if selected_volume {
    guard archive_volume_path(uri) else {
      raise ArchiveInputError(
        "Volume URI must be a query-free origin-relative Redfish path",
      )
    }
  } else {
    if structured && archive_report_path(uri) is None {
      raise ArchiveInputError(
        "Storage URI cannot be represented safely in the report",
      )
    }
    ignore(@moonredfish.parse_resource(uri, Json::empty_object())) catch {
      _ =>
        raise ArchiveInputError(
          "Storage URI must be an origin-relative Redfish path",
        )
    }
  }
  let earlier = load_drive_archive(earlier_path, "Earlier")
  let later = load_drive_archive(later_path, "Later")
  guard earlier.service == later.service else {
    raise ArchiveInputError("Archive service labels differ")
  }
  guard earlier.resources.contains(uri) else {
    raise ArchiveInputError(
      "Earlier archive does not contain the selected " + kind + " resource",
    )
  }
  guard later.resources.contains(uri) else {
    raise ArchiveInputError(
      "Later archive does not contain the selected " + kind + " resource",
    )
  }
  let before = @moonredfish.Client::from_inventory(earlier.replay_resources()) catch {
    _ =>
      raise ArchiveInputError("Earlier archive contains an invalid Redfish URI")
  }
  let after = @moonredfish.Client::from_inventory(later.replay_resources()) catch {
    _ =>
      raise ArchiveInputError("Later archive contains an invalid Redfish URI")
  }
  if selected_volume {
    compare_volume_roles(before, after, uri, structured~) catch {
      _ =>
        raise ArchiveInputError("Archives could not supply the selected Volume")
    }
  } else {
    compare_storage_drives(before, after, uri, archived=true, structured~) catch {
      _ =>
        raise ArchiveInputError(
          "Archives could not supply the selected Storage drive declarations",
        )
    }
  }
}
