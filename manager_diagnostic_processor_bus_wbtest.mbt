///|
async test "manager CPU and bus diagnostics preserve independent observations and bus order" {
  let manager = "/redfish/v1/Managers/demo"
  let uri = manager + "/Telemetry/diagnostics"
  let body = @json.parse(
    (
      #|{"ProcessorStatistics":{"KernelPercent":0,"UserPercent":12.5},
      #| "I2CBuses":[{"I2CBusName":"shared-label","BusErrorCount":0,"NACKCount":null,"TotalTransactionCount":9007199254740993},
      #| {"I2CBusName":"shared-label","NACKCount":3,"TotalTransactionCount":9007199254740992}]}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (manager, { "ManagerDiagnosticData": { "@odata.id": Json::string(uri) } }),
      (uri, body),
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
  guard owner.diagnostic_data(client) is Value(data) &&
    data.processor_statistics() is Value(cpu) &&
    data.i2c_buses() is Value([a, b]) else {
    fail("expected independently reported diagnostic values")
  }
  assert_eq(cpu.kernel_percent.value(), Some(0.0))
  assert_eq(cpu.user_percent.value(), Some(12.5))
  assert_eq(a.name.value(), Some("shared-label"))
  assert_eq(b.name.value(), Some("shared-label"))
  assert_eq(a.bus_error_count.value(), Some(0L))
  assert_true(a.nack_count is Null)
  assert_eq(a.total_transaction_count.value(), Some(9007199254740993L))
  assert_true(b.bus_error_count is Missing)
  assert_eq(b.nack_count.value(), Some(3L))
  assert_eq(b.total_transaction_count.value(), Some(9007199254740992L))
  assert_eq(reads, [manager, uri])
}

///|
test "optional manager processor and bus values are validated independently" {
  let uri = "/redfish/v1/Managers/demo/Telemetry/diagnostics"
  let absent = parse_resource(uri, {}).manager_diagnostic_data()
  assert_true(absent.processor_statistics() is Missing)
  assert_true(absent.i2c_buses() is Missing)
  let empty = parse_resource(uri, {
    "ProcessorStatistics": null,
    "I2CBuses": [],
  }).manager_diagnostic_data()
  assert_true(empty.processor_statistics() is Null)
  assert_true(empty.i2c_buses() is Value([]))
  let malformed_bus = parse_resource(uri, {
    "ProcessorStatistics": { "UserPercent": null },
    "I2CBuses": [{ "NACKCount": 1.5 }],
  }).manager_diagnostic_data()
  guard malformed_bus.processor_statistics() is Value(cpu) else {
    fail("a malformed bus must not hide reported CPU observations")
  }
  assert_true(cpu.user_percent is Null && cpu.kernel_percent is Missing)
  try malformed_bus.i2c_buses() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected noninteger bus counters to be rejected")
  }
  let malformed_cpu = parse_resource(uri, {
    "FreeStorageSpaceKiB": 0,
    "ProcessorStatistics": { "KernelPercent": "5" },
    "I2CBuses": [{ "I2CBusName": "" }],
  }).manager_diagnostic_data()
  assert_eq(malformed_cpu.free_storage_space_kib.value(), Some(0L))
  guard malformed_cpu.i2c_buses() is Value([bus]) else {
    fail("malformed CPU readings must not hide bus observations")
  }
  assert_eq(bus.name.value(), Some(""))
  try malformed_cpu.processor_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected wrong-type percent to be rejected")
  }
}
