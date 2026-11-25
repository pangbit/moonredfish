///|
async test "manager memory capacity and ECC are independent exact reports, not host summaries" {
  let manager = "/redfish/v1/Managers/demo"
  let uri = manager + "/Telemetry/diagnostics"
  let wire = @json.parse(
    (
      #|{"FreeStorageSpaceKiB":512,
      #| "MemoryStatistics":{"TotalBytes":9007199254740993,"AvailableBytes":9007199254740992,
      #|  "FreeBytes":0,"UsedBytes":null,"BuffersAndCacheBytes":128},
      #| "MemoryECCStatistics":{"CorrectableECCErrorCount":3,"UncorrectableECCErrorCount":0}}
    ),
    preserve_number_repr=true,
  )
  let fake = Client::from_inventory(
    Map([
      (
        manager,
        {
          "ManagerDiagnosticData": { "@odata.id": Json::string(uri) },
          "Links": {
            "ManagerForServers": [{ "@odata.id": "/redfish/v1/Systems/node" }],
          },
        },
      ),
      (uri, wire),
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
    data.memory_statistics() is Value(memory) &&
    data.memory_ecc_statistics() is Value(ecc) else {
    fail("expected both reported manager-only memory objects")
  }
  assert_eq(data.free_storage_space_kib.value(), Some(512L))
  assert_eq(memory.total_bytes.value(), Some(9007199254740993L))
  assert_eq(memory.available_bytes.value(), Some(9007199254740992L))
  assert_eq(memory.free_bytes.value(), Some(0L))
  assert_true(memory.used_bytes is Null)
  assert_true(memory.shared_bytes is Missing)
  assert_eq(memory.buffers_and_cache_bytes.value(), Some(128L))
  assert_eq(ecc.correctable_ecc_error_count.value(), Some(3L))
  assert_eq(ecc.uncorrectable_ecc_error_count.value(), Some(0L))
  assert_eq(reads, [manager, uri])
}

///|
test "manager memory and ECC optional decoding stays independent" {
  let uri = "/redfish/v1/Managers/demo/Telemetry/diagnostics"
  let empty = parse_resource(uri, {
    "MemoryStatistics": {},
    "MemoryECCStatistics": null,
  }).manager_diagnostic_data()
  guard empty.memory_statistics() is Value(memory) else {
    fail("expected empty reported manager memory statistics")
  }
  assert_true(memory.used_bytes is Missing)
  assert_true(empty.memory_ecc_statistics() is Null)
  let malformed_memory = parse_resource(uri, {
    "MemoryStatistics": { "TotalBytes": 0.25 },
    "MemoryECCStatistics": { "CorrectableECCErrorCount": null },
  }).manager_diagnostic_data()
  guard malformed_memory.memory_ecc_statistics() is Value(ecc) else {
    fail("one invalid memory object must not hide ECC")
  }
  assert_true(ecc.correctable_ecc_error_count is Null)
  assert_true(ecc.uncorrectable_ecc_error_count is Missing)
  try malformed_memory.memory_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a fractional byte count to fail")
  }
  let malformed_ecc = parse_resource(uri, {
    "FreeStorageSpaceKiB": 0,
    "MemoryStatistics": { "SharedBytes": 42 },
    "MemoryECCStatistics": { "UncorrectableECCErrorCount": "0" },
  }).manager_diagnostic_data()
  assert_eq(malformed_ecc.free_storage_space_kib.value(), Some(0L))
  assert_eq(
    malformed_ecc.memory_statistics().value().unwrap().shared_bytes.value(),
    Some(42L),
  )
  try malformed_ecc.memory_ecc_statistics() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a noninteger ECC count to fail")
  }
  let omitted = parse_resource(uri, {}).manager_diagnostic_data()
  assert_true(omitted.memory_statistics() is Missing)
  assert_true(omitted.memory_ecc_statistics() is Missing)
}
