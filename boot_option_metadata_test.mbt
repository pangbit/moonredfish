///|
test "boot option metadata related count and defaults" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#BootOption.BootOption",
    "@odata.type": "#BootOption.v1_0_6.BootOption",
    "Oem": { "Synthetic": true },
    "Alias": "Pxe",
    "BootOptionReference": "Boot0001",
    "DisplayName": "Synthetic boot",
    "UefiDevicePath": "PciRoot(0x0)/Pci(0x1,0x0)",
    "BootOptionEnabled": true,
    "RelatedItem@odata.count": 2,
    "RelatedItem": [{ "@odata.id": "/redfish/v1/Systems/1" }],
  }
  let option = @moonredfish.parse_resource("/redfish/v1/BootOptions/1", raw).boot_option()
  assert_eq(option.resource.json, raw)
  assert_eq(option.boot_alias.value(), Some("Pxe"))
  assert_eq(option.boot_option_reference.value(), Some("Boot0001"))
  assert_eq(option.display_name.value(), Some("Synthetic boot"))
  assert_eq(option.uefi_device_path.value(), Some("PciRoot(0x0)/Pci(0x1,0x0)"))
  assert_eq(option.boot_option_enabled.value(), Some(true))
  assert_eq(
    option.odata_context.value(),
    Some("/redfish/v1/$metadata#BootOption.BootOption"),
  )
  assert_eq(option.odata_type.value(), Some("#BootOption.v1_0_6.BootOption"))
  assert_eq(option.oem.value(), Some({ "Synthetic": true }))
  assert_eq(option.related_item_count.value(), Some(2L))
  for raw in ([{}, { "RelatedItem@odata.count": null }] : Array[Json]) {
    let option = @moonredfish.parse_resource("/redfish/v1/BootOptions/1", raw).boot_option()
    assert_eq(option.related_item_count.value(), Some(0L))
    assert_eq(option.odata_context.value(), Some(""))
    assert_true(option.oem is Missing)
  }
  assert_eq(
    @moonredfish.parse_resource("/redfish/v1/BootOptions/1", {
      "RelatedItem@odata.count": -1,
    }).boot_option().related_item_count.value(),
    Some(-1L),
  )
  for
    raw in (
      [{ "@odata.type": false }, { "RelatedItem@odata.count": 1.5 }] :
      Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/BootOptions/1", raw).boot_option(),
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
async test "empty related items and typed direct collection reads" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let option = @moonredfish.parse_resource("/redfish/v1/BootOptions/1", {}).boot_option()
  let related = option.related_item(client)
  assert_true(related.items is Null && related.failures.is_empty())
  let body = "{\"Id\":\"Boot\",\"@odata.type\":\"#BootOption.v1_0_6.BootOption\",\"BootOptionEnabled\":true}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let option = client.get_boot_option("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(option.boot_option_enabled.value(), Some(true))
    assert_eq(option.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"Alias\":\"Pxe\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_boot_options(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline boot option")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].boot_alias.value(), Some("Pxe"))
      assert_true(result.failures.is_empty())
    },
  )
}

///|
async test "related item reads preserve duplicate URI occurrences" {
  let entity = "/redfish/v1/Systems/1"
  let option = @moonredfish.parse_resource("/redfish/v1/BootOptions/1", {
    "RelatedItem": [
      { "@odata.id": @json.to_json(entity) },
      { "@odata.id": @json.to_json(entity) },
    ],
  }).boot_option()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[entity] = (200, "{\"Id\":\"System\",\"Name\":\"Synthetic System\"}")
  with_query_routes(routes, [entity, entity], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = option.related_item(client)
    guard result.items is Value(items) else {
      fail("expected related resources")
    }
    assert_eq(items.length(), 2)
    assert_eq(items.map(item => item.id), [Some("System"), Some("System")])
    assert_true(result.failures.is_empty())
  })
}
