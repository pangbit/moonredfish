///|
fn saved_battery_detail(records : Map[String, Json], key : String) -> String raise {
  guard records.get(key) is Some(body) else { return "unknown (not captured)" }
  if body is { "error": Object(_), .. } { return "unknown (saved error)" }
  let resource = @moonredfish.parse_resource(key, body)
  guard controller_report_type(resource, "Battery") else {
    return "unknown (expected Battery)"
  }
  let battery = resource.battery()
  "Battery ChargeState=\{quoted_field_text(battery.charge_state)}"
}

///|
fn saved_controller_batteries(
  records : Map[String, Json],
  owner : String,
) -> Array[String] raise {
  guard records.get(owner) is Some(body) else { fail("storage controller not captured") }
  let resource = @moonredfish.parse_resource(owner, body)
  guard !(body is { "error": Object(_), .. }) &&
    controller_report_type(resource, "StorageController") else {
    fail("expected a saved StorageController record")
  }
  match resource.storage_controller().battery_links() {
    Missing => ["Links.Batteries: not reported"]
    Null => ["Links.Batteries: null"]
    Value([]) => ["Links.Batteries: []"]
    Value(links) =>
      links.map(link => {
        guard link is Some(key) else { return "unknown (unreadable battery link)" }
        let detail = saved_battery_detail(records, key) catch {
          _ => "unknown (unreadable record)"
        }
        "\{Json::string(key).stringify()} | \{detail}"
      })
  }
}
