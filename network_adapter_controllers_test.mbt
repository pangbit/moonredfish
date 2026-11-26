///|
test "adapter controllers keep each row's firmware and reported capability counts" {
  let adapter = @moonredfish.parse_resource("/redfish/v1/Chassis/demo/NetworkAdapters/A", {
    "PortAggregation": { "TotalPhysicalPorts": 8 },
    "Controllers": [
      { "FirmwarePackageVersion": "02.10", "ControllerCapabilities": {
          "NetworkPortCount": 2, "NetworkDeviceFunctionCount": 0,
      } },
      null,
      {},
      { "FirmwarePackageVersion": "", "ControllerCapabilities": {
          "NetworkPortCount": 0, "NetworkDeviceFunctionCount": null,
      } },
      { "FirmwarePackageVersion": null, "ControllerCapabilities": null },
    ],
  }).network_adapter()
  guard adapter.controllers() is Value([Value(first), Null, Value(empty), Value(last), Value(unset)]) else {
    fail("expected five rows in reported order")
  }
  guard first.controller_capabilities is Value(a) && last.controller_capabilities is Value(b) else {
    fail("expected capability counts on their own controller rows")
  }
  assert_true(first.firmware_package_version is Value("02.10"))
  assert_true(a.network_port_count is Value(2L) && a.network_device_function_count is Value(0L))
  assert_true(empty.firmware_package_version is Missing && empty.controller_capabilities is Missing)
  assert_true(last.firmware_package_version is Value("") && b.network_port_count is Value(0L))
  assert_true(b.network_device_function_count is Null)
  assert_true(unset.firmware_package_version is Null && unset.controller_capabilities is Null)
}

///|
test "adapter controllers preserve missing, null and empty declarations" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
  let read = (body : Json) => @moonredfish.parse_resource(uri, body).network_adapter().controllers()
  assert_true(read({ "Controllers@odata.count": 3 }) is Missing)
  assert_true(read({ "Controllers": null }) is Null)
  assert_true(read({ "Controllers": [] }) is Value([]))
  guard read({ "Controllers": [{ "ControllerCapabilities": {}, "NetworkPortCount": 9 }] })
    is Value([Value(row)]) && row.controller_capabilities is Value(counts) else {
    fail("expected explicit empty capability object")
  }
  assert_true(counts.network_port_count is Missing && counts.network_device_function_count is Missing)
}
