///|
async test "manager diagnostics report service-root uptime and boot stages without consulting other links" {
  let manager = "/redfish/v1/Managers/demo"
  let uri = manager + "/Telemetry/diagnostics"
  let payload = @json.parse(
    (
      #|{"ServiceRootUptimeSeconds":3600.25,"FreeStorageSpaceKiB":9007199254740993,
      #| "BootTimeStatistics":{"FirmwareTimeSeconds":2.25,"InitrdTimeSeconds":null,
      #| "KernelTimeSeconds":0,"LoaderTimeSeconds":1.5},
      #| "Actions":{"#ManagerDiagnosticData.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        manager,
        {
          "Id": "demo",
          "ManagerType": "BMC",
          "ManagerDiagnosticData": { "@odata.id": Json::string(uri) },
          "LogServices": { "@odata.id": Json::string(manager + "/Logs") },
        },
      ),
      (uri, payload),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get(manager).manager_info()
  assert_eq(reads, [manager])
  guard owner.diagnostic_data(client) is Value(reading) &&
    reading.boot_time_statistics() is Value(boot) else {
    fail("expected the manager's reported service and boot observations")
  }
  assert_eq(reading.resource.uri, uri)
  assert_eq(reading.service_root_uptime_seconds.value(), Some(3600.25))
  assert_eq(reading.free_storage_space_kib.value(), Some(9007199254740993L))
  assert_eq(boot.firmware_time_seconds.value(), Some(2.25))
  assert_true(boot.initrd_time_seconds is Null)
  assert_eq(boot.kernel_time_seconds.value(), Some(0.0))
  assert_eq(boot.loader_time_seconds.value(), Some(1.5))
  assert_true(boot.user_space_time_seconds is Missing)
  assert_eq(reads, [manager, uri])
  assert_eq(client.get_manager_diagnostic_data(uri).resource.uri, uri)
  assert_eq(reads, [manager, uri, uri])
}

///|
async test "diagnostic declarations distinguish absent, null and a supplied expanded view" {
  let manager = "/redfish/v1/Managers/demo"
  let uri = manager + "/Telemetry/diagnostics"
  let fake = Client::from_inventory(
    Map([(uri, { "ServiceRootUptimeSeconds": 45.5 })]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(manager, {}).manager_info()
  let explicit = parse_resource(manager, { "ManagerDiagnosticData": null }).manager_info()
  assert_true(absent.diagnostic_data(client) is Missing)
  assert_true(explicit.diagnostic_data(client) is Null)
  let owner = parse_resource(manager, {
    "ManagerDiagnosticData": {
      "@odata.id": Json::string(uri),
      "Id": "expanded",
      "ServiceRootUptimeSeconds": 0,
    },
  }).manager_info()
  guard owner.diagnostic_data(client) is Value(saved) else {
    fail("expected the supplied diagnostic observation")
  }
  assert_eq(saved.service_root_uptime_seconds.value(), Some(0.0))
  assert_eq(reads, [])
  guard owner.diagnostic_data(client) is Value(latest) else {
    fail("expected the link after consuming the expanded observation")
  }
  assert_eq(latest.service_root_uptime_seconds.value(), Some(45.5))
  assert_eq(reads, [uri])
}

///|
test "optional boot times are validated independently from manager uptime and storage" {
  let uri = "/redfish/v1/Managers/demo/Telemetry/diagnostics"
  let reading = parse_resource(uri, {
    "ServiceRootUptimeSeconds": 0,
    "FreeStorageSpaceKiB": null,
    "BootTimeStatistics": { "LoaderTimeSeconds": "2.5" },
  }).manager_diagnostic_data()
  assert_eq(reading.service_root_uptime_seconds.value(), Some(0.0))
  assert_true(reading.free_storage_space_kib is Null)
  try reading.boot_time_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected malformed boot time to be rejected independently")
  }
  assert_true(
    parse_resource(uri, {}).manager_diagnostic_data().boot_time_statistics()
    is Missing,
  )
  assert_true(
    parse_resource(uri, { "BootTimeStatistics": null })
    .manager_diagnostic_data()
    .boot_time_statistics()
    is Null,
  )
}
