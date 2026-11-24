///|
fn simple_storage_health(status : @moonredfish.Health) -> Json {
  {
    "State": parity_value(status.state),
    "Health": parity_value(status.health),
    "HealthRollup": parity_value(status.health_rollup),
  }
}

///|
fn simple_storage_device_json(item : @moonredfish.Device) -> Json {
  {
    "CapacityBytes": policy_unsigned_json(item.capacity_bytes),
    "Manufacturer": parity_value(item.manufacturer),
    "Model": parity_value(item.model),
    "Name": parity_value(item.name),
    "Oem": key_oem(item.oem),
    "Status": simple_storage_health(item.status),
  }
}

///|
fn simple_storage_devices_json(
  field : @moonredfish.Field[Array[@moonredfish.Device]],
) -> Json {
  match field {
    Null => { "state": "nil" }
    Missing => { "state": "missing" }
    Value(items) =>
      {
        "state": "value",
        "value": @json.to_json(items.map(simple_storage_device_json)),
      }
  }
}

///|
fn simple_storage_json(item : @moonredfish.SimpleStorage) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "fields": {
      "Devices": simple_storage_devices_json(item.devices),
      "ODataContext": parity_value(item.odata_context),
      "ODataType": parity_value(item.odata_type),
      "Oem": key_oem(item.oem),
      "Status": simple_storage_health(item.status),
      "UefiDevicePath": parity_value(item.uefi_device_path),
    },
  }
}

///|
async fn simple_storage_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/SimpleStorageReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid simple storage manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is {
        "ID": String(id),
        "URI": String(uri),
        "Operation": String(operation),
        ..
      } else {
      fail("invalid simple storage case")
    }
    if operation == "list" {
      out[id] = typed_collection_json(
        c.list_referenced_simple_storages(uri),
        simple_storage_json,
      )
      continue
    }
    out[id] = try {
      let simple = c.get_simple_storage(uri)
      if operation == "chassis" {
        match simple.chassis(c) {
          Null => { "ok": true, "error": "", "value": { "state": "nil" } }
          Missing => fail("unexpected missing chassis")
          Value(chassis) =>
            {
              "ok": true,
              "error": "",
              "value": {
                "state": "value",
                "value": {
                  "uri": @json.to_json(chassis.resource.uri),
                  "id": optional(chassis.resource.id),
                  "Manufacturer": parity_value(chassis.manufacturer),
                },
              },
            }
        }
      } else if operation == "storage" {
        match simple.storage(c) {
          Null => { "ok": true, "error": "", "value": { "state": "nil" } }
          Missing => fail("unexpected missing storage")
          Value(storage) =>
            {
              "ok": true,
              "error": "",
              "value": {
                "state": "value",
                "value": {
                  "uri": @json.to_json(storage.resource.uri),
                  "id": optional(storage.resource.id),
                  "Status": pcie_health(storage.status),
                },
              },
            }
        }
      } else {
        { "ok": true, "error": "", "value": simple_storage_json(simple) }
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) | @moonredfish.HttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected simple storage error")
    }
  }
  { "cases": @json.to_json(out) }
}
