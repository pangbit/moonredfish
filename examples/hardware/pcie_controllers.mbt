///|
fn controller_report_type(resource : @moonredfish.Resource, name : String) -> Bool {
  guard resource.resource_type is Some(kind) else { return false }
  match kind.split(".").to_array() {
    [ns, leaf] => ns == "#" + name && leaf == name
    [ns, version, leaf] =>
      ns == "#" + name && leaf == name &&
      re"^v[0-9]+_[0-9]+_[0-9]+$".execute(version) is Some(_)
    _ => false
  }
}

///|
fn saved_controller_detail(
  records : Map[String, Json],
  reference : String,
) -> String raise {
  let (key, index) = match reference.split_once("#") {
    None => (reference, None)
    Some((base, fragment)) => {
      guard fragment.strip_prefix("/StorageControllers/") is Some(slot) else {
        return "unknown (unsupported reference)"
      }
      let i = @string.parse_int(slot, radix=10) catch {
        _ => return "unknown (unsupported index)"
      }
      guard i >= 0 && slot == i.to_string() else {
        return "unknown (unsupported index)"
      }
      (base.to_owned(), Some(i))
    }
  }
  guard records.get(key) is Some(body) else { return "unknown (not captured)" }
  if body is { "error": Object(_), .. } { return "unknown (saved error)" }
  let resource = @moonredfish.parse_resource(key, body)
  match index {
    None => {
      guard controller_report_type(resource, "StorageController") else {
        return "unknown (expected StorageController)"
      }
      let row = resource.storage_controller()
      "standalone Model=\{quoted_field_text(row.model)} FirmwareVersion=\{quoted_field_text(row.firmware_version)}"
    }
    Some(i) => {
      guard controller_report_type(resource, "Storage") else {
        return "unknown (expected Storage)"
      }
      match resource.storage().embedded_controller_at(i) {
        Missing => "unknown (slot not captured)"
        Null => "unknown (null array or slot)"
        Value(row) =>
          "embedded MemberId=\{quoted_field_text(row.member_id)} Model=\{quoted_field_text(row.model)} FirmwareVersion=\{quoted_field_text(row.firmware_version)}"
      }
    }
  }
}

///|
fn saved_pcie_controllers(
  records : Map[String, Json],
  owner : String,
) -> Array[String] raise {
  guard records.get(owner) is Some(body) else { fail("PCIeFunction not captured") }
  let resource = @moonredfish.parse_resource(owner, body)
  guard !(body is { "error": Object(_), .. }) && controller_report_type(resource, "PCIeFunction") else {
    fail("expected a saved PCIeFunction record")
  }
  match resource.pcie_function().storage_controller_references() {
    Missing => ["Links.StorageControllers: not reported"]
    Null => ["Links.StorageControllers: null"]
    Value([]) => ["Links.StorageControllers: []"]
    Value(refs) =>
      refs.map(reference => {
        guard reference is Some(key) else { return "unknown (no declared @odata.id)" }
        let detail = saved_controller_detail(records, key) catch {
          _ => "unknown (unreadable record)"
        }
        "\{Json::string(key).stringify()} | \{detail}"
      })
  }
}
