///|
test "simple storage model preserves devices defaults and uint boundaries" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#SimpleStorage.SimpleStorage",
    "@odata.type": "#SimpleStorage.v1_3_2.SimpleStorage",
    "Oem": { "Synthetic": true },
    "UefiDevicePath": "PciRoot(0x0)/Pci(0x1,0x0)",
    "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Warning" },
    "Devices": [
      {
        "Name": "Disk",
        "Manufacturer": "Synthetic",
        "Model": "Future",
        "CapacityBytes": 1024,
        "Oem": { "Device": true },
        "Status": { "State": "Absent", "Health": "Critical" },
      },
      null,
    ],
  }
  let simple = @moonredfish.parse_resource(
    "/redfish/v1/Systems/1/SimpleStorage/1", raw,
  ).simple_storage()
  assert_eq(simple.resource.json, raw)
  assert_eq(
    simple.odata_type.value(),
    Some("#SimpleStorage.v1_3_2.SimpleStorage"),
  )
  assert_eq(simple.uefi_device_path.value(), Some("PciRoot(0x0)/Pci(0x1,0x0)"))
  assert_eq(simple.status.health.value(), Some("OK"))
  guard simple.devices is Value(devices) else { fail("expected devices") }
  assert_eq(devices.length(), 2)
  assert_eq(devices[0].capacity_bytes.value(), Some(1024UL))
  assert_eq(devices[0].status.health.value(), Some("Critical"))
  assert_eq(devices[1].manufacturer.value(), Some(""))
  assert_true(devices[1].capacity_bytes is Null)
  assert_eq(devices[1].status.state.value(), Some(""))
  let empty = @moonredfish.parse_resource("/redfish/v1/SimpleStorage/empty", {}).simple_storage()
  assert_true(empty.devices is Null && empty.oem is Missing)
  assert_eq(empty.uefi_device_path.value(), Some(""))
  assert_eq(empty.status.health.value(), Some(""))
  let max = @json.parse(
    "{\"Devices\":[{\"CapacityBytes\":18446744073709551615}]}",
    preserve_number_repr=true,
  )
  let parsed = @moonredfish.parse_resource("/redfish/v1/SimpleStorage/max", max).simple_storage()
  guard parsed.devices is Value(max_devices) else {
    fail("expected maximum capacity")
  }
  assert_eq(max_devices[0].capacity_bytes.value(), Some(18446744073709551615UL))
  for text in ["-1", "1.0", "1e3", "18446744073709551616"] {
    let invalid = @json.parse(
      "{\"Devices\":[{\"CapacityBytes\":" + text + "}]}",
      preserve_number_repr=true,
    )
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource(
            "/redfish/v1/SimpleStorage/invalid", invalid,
          ).simple_storage(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  for raw in ([{ "Devices": {} }, { "Status": { "Health": 1 } }] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/SimpleStorage/invalid", raw).simple_storage(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
async test "simple storage direct collection and empty links" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let empty = @moonredfish.parse_resource("/redfish/v1/SimpleStorage/empty", {}).simple_storage()
  assert_true(empty.chassis(client) is Null && empty.storage(client) is Null)
  let no_items = client.list_referenced_simple_storages("")
  assert_true(no_items.items is Null && no_items.failures.is_empty())
  let body = "{\"Id\":\"simple\",\"Devices\":[{\"Name\":\"Disk\",\"CapacityBytes\":2048}]}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let simple = client.get_simple_storage(
      "/redfish/v1/AccountServiceBudgetTest",
    )
    guard simple.devices is Value(devices) else {
      fail("expected direct device")
    }
    assert_eq(devices[0].capacity_bytes.value(), Some(2048UL))
    assert_eq(simple.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"UefiDevicePath\":\"FuturePath\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_simple_storages(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline storage")
      }
      assert_eq(items.map(item => item.uefi_device_path.value()), [
        Some("FuturePath"),
      ])
      assert_true(result.failures.is_empty())
    },
  )
}

///|
async test "simple storage follows independent chassis and storage links" {
  let simple_path = "/redfish/v1/Systems/1/SimpleStorage/1"
  let chassis_path = "/redfish/v1/Chassis/1"
  let storage_path = "/redfish/v1/Systems/1/Storage/1"
  let simple = @moonredfish.parse_resource(simple_path, {
    "Links": {
      "Chassis": { "@odata.id": "", "href": @json.to_json(chassis_path) },
      "Storage": {
        "@odata.id": @json.to_json(storage_path),
        "href": "/redfish/v1/MustNotFetch",
      },
    },
  }).simple_storage()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[chassis_path] = (
    200, "{\"Id\":\"chassis\",\"Manufacturer\":\"Synthetic\"}",
  )
  routes[storage_path] = (
    200, "{\"Id\":\"storage\",\"Status\":{\"Health\":\"OK\"}}",
  )
  with_query_routes(routes, [chassis_path, storage_path], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    guard simple.chassis(client) is Value(chassis) else {
      fail("expected chassis")
    }
    guard simple.storage(client) is Value(storage) else {
      fail("expected storage")
    }
    assert_eq(chassis.manufacturer.value(), Some("Synthetic"))
    guard storage.status is Value(status) else {
      fail("expected storage status")
    }
    assert_eq(status.health.value(), Some("OK"))
  })
}
