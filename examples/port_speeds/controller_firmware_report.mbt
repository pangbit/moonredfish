///|
fn saved_image(resources : Map[String, Json], key : String) -> Json {
  let fields : Map[String, Json] = { "key": Json::string(key) }
  let capture = match resources.get(key) {
    None => "not_captured"
    Some({ "error": Object(_), .. }) => "captured_error"
    Some(body) =>
      match body {
        { "@odata.type": String(kind), .. } =>
          if kind.has_prefix("#SoftwareInventory.") &&
            kind.has_suffix(".SoftwareInventory") {
            try {
              let image = @moonredfish.parse_resource(key, body).software_inventory()
              put_reported(fields, "Version", image.version, Json::string)
              "captured"
            } catch {
              _ => "invalid_record"
            }
          } else {
            "wrong_type"
          }
        _ => "unverified_type"
      }
  }
  fields["capture"] = Json::string(capture)
  Json::object(fields)
}

///|
fn controller_firmware_json(
  resources : Map[String, Json],
  owner : String,
) -> Json raise {
  guard resources.get(owner) is Some(body) else {
    fail("adapter missing from archive")
  }
  let resource = @moonredfish.parse_resource(owner, body)
  check_report_resource(resource, "NetworkAdapter", "adapter")
  let fields = Map([])
  put_reported(
    fields,
    "Controllers",
    resource.network_adapter().controller_firmware(),
    rows => {
      nullable_array(rows, row => {
        let entry = Map([])
        put_reported(
          entry,
          "FirmwarePackageVersion",
          row.firmware_package_version,
          Json::string,
        )
        put_reported(
          entry,
          "ActiveSoftwareImage",
          row.active_software_image_uri,
          key => saved_image(resources, key),
        )
        put_reported(entry, "SoftwareImages", row.software_image_uris, keys => {
          nullable_array(keys, key => saved_image(resources, key))
        })
        Json::object(entry)
      })
    },
  )
  {
    "schema_version": 1,
    "adapter": Json::string(owner),
    "firmware": Json::object(fields),
  }
}
