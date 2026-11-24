///|
test "secure boot metadata enums and current next state" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#SecureBoot.SecureBoot",
    "@odata.type": "#SecureBoot.v1_1_2.SecureBoot",
    "Oem": { "Synthetic": true },
    "SecureBootCurrentBoot": "Enabled",
    "SecureBootMode": "UserMode",
    "SecureBootEnable": true,
  }
  let boot = @moonredfish.parse_resource("/redfish/v1/SecureBoot", raw).secure_boot()
  assert_eq(boot.resource.json, raw)
  assert_eq(boot.secure_boot_current_boot.value(), Some("Enabled"))
  assert_eq(boot.secure_boot_mode.value(), Some("UserMode"))
  assert_eq(boot.secure_boot_enable.value(), Some(true))
  assert_eq(
    boot.odata_context.value(),
    Some("/redfish/v1/$metadata#SecureBoot.SecureBoot"),
  )
  assert_eq(boot.odata_type.value(), Some("#SecureBoot.v1_1_2.SecureBoot"))
  assert_eq(boot.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    [
      @moonredfish.ResetAllKeysToDefaultResetKeysType,
      @moonredfish.DeleteAllKeysResetKeysType,
      @moonredfish.DeletePKResetKeysType,
    ],
    ["ResetAllKeysToDefault", "DeleteAllKeys", "DeletePK"],
  )
  assert_eq(
    [
      @moonredfish.EnabledSecureBootCurrentBootType,
      @moonredfish.DisabledSecureBootCurrentBootType,
    ],
    ["Enabled", "Disabled"],
  )
  assert_eq(
    [
      @moonredfish.SetupModeSecureBootModeType,
      @moonredfish.UserModeSecureBootModeType,
      @moonredfish.AuditModeSecureBootModeType,
      @moonredfish.DeployedModeSecureBootModeType,
    ],
    ["SetupMode", "UserMode", "AuditMode", "DeployedMode"],
  )
}

///|
async test "secure boot defaults malformed fields and empty database navigation" {
  let boot = @moonredfish.parse_resource("/redfish/v1/SecureBoot", {
    "SecureBootCurrentBoot": null,
    "SecureBootMode": null,
    "SecureBootEnable": null,
    "Oem": null,
  }).secure_boot()
  assert_true(boot.secure_boot_current_boot is Null)
  assert_true(boot.secure_boot_mode is Null)
  assert_true(boot.secure_boot_enable is Null)
  assert_true(boot.oem is Null)
  let future = @moonredfish.parse_resource("/redfish/v1/SecureBoot", {
    "SecureBootCurrentBoot": "FutureCurrent",
    "SecureBootMode": "FutureMode",
  }).secure_boot()
  assert_eq(future.secure_boot_current_boot.value(), Some("FutureCurrent"))
  assert_eq(future.secure_boot_mode.value(), Some("FutureMode"))
  for
    raw in ([{ "@odata.type": false }, { "SecureBootEnable": 1 }] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/SecureBoot", raw).secure_boot(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let empty = @moonredfish.parse_resource("/redfish/v1/SecureBoot", {}).secure_boot()
  let result = empty.secure_boot_databases(client)
  assert_true(result.items is Null && result.failures.is_empty())
}

///|
async test "secure boot direct collection and typed database reads" {
  let body = "{\"Id\":\"Boot\",\"@odata.type\":\"#SecureBoot.v1_1_2.SecureBoot\",\"SecureBootEnable\":true}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let boot = client.get_secure_boot("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(boot.secure_boot_enable.value(), Some(true))
    assert_eq(boot.resource.raw_data(), @utf8.encode(body))
  })
  with_account_service_response(
    "{\"Members\":[{\"Id\":\"inline\",\"SecureBootMode\":\"UserMode\"}]}",
    0,
    async fn(endpoint) {
      let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
      let result = client.list_referenced_secure_boots(
        "/redfish/v1/AccountServiceBudgetTest",
      )
      guard result.items is Value(items) else {
        fail("expected inline secure boot")
      }
      assert_eq(items.length(), 1)
      assert_eq(items[0].secure_boot_mode.value(), Some("UserMode"))
      assert_true(result.failures.is_empty())
    },
  )
  let collection = "/redfish/v1/SecureBoot/Databases"
  let second = collection + "/2"
  let boot = @moonredfish.parse_resource("/redfish/v1/SecureBoot", {
    "SecureBootDatabases": { "@odata.id": @json.to_json(collection) },
  }).secure_boot()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[collection] = (
    200,
    "{\"Members\":[{\"Id\":\"1\",\"DatabaseId\":\"PK\"},{\"@odata.id\":\"" +
    second +
    "\"},{\"@odata.id\":\"" +
    second +
    "\"}]}",
  )
  routes[second] = (200, "{\"Id\":\"2\",\"DatabaseId\":\"KEK\"}")
  with_query_routes(routes, [collection, second, second], async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let result = boot.secure_boot_databases(client)
    guard result.items is Value(items) else {
      fail("expected secure boot databases")
    }
    assert_eq(items.map(item => item.resource.id), [
      Some("1"),
      Some("2"),
      Some("2"),
    ])
    assert_eq(items.map(item => item.database_id.value()), [
      Some("PK"),
      Some("KEK"),
      Some("KEK"),
    ])
    assert_true(result.failures.is_empty())
  })
}
