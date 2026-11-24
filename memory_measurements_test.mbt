///|
test "memory retains the reported capacity and technology-specific speed" {
  let uri = "/redfish/v1/Systems/Synthetic/Memory/1"
  for (device, speed) in [("DDR5", 5600.0), ("SDRAM", 133.0)] {
    let memory = @moonredfish.parse_resource(uri, {
      "MemoryDeviceType": Json::string(device),
      "OperatingSpeedMhz": Json::number(speed),
      "CapacityMiB": 8192,
    }).memory()
    assert_eq(memory.memory_device_type.value(), Some(device))
    assert_eq(memory.operating_speed_mhz.value(), Some(speed))
    assert_eq(memory.capacity_mib.value(), Some(8192.0))
  }
  let partial = @moonredfish.parse_resource(uri, { "CapacityMiB": null }).memory()
  assert_true(partial.capacity_mib is Null)
  assert_true(partial.operating_speed_mhz is Missing)
  let raw = @json.parse(
    "{\"OperatingSpeedMhz\":3.2e3,\"CapacityMiB\":0.0}",
    preserve_number_repr=true,
  )
  let whole = @moonredfish.parse_resource(uri, raw).memory()
  assert_eq(whole.operating_speed_mhz.value(), Some(3200.0))
  assert_eq(whole.capacity_mib.value(), Some(0.0))
}

///|
test "memory rejects fractional capacity and speed before numeric rounding" {
  let uri = "/redfish/v1/Systems/Synthetic/Memory/1"
  for key in ["CapacityMiB", "OperatingSpeedMhz"] {
    let rounded = @json.parse(
      "{\"\{key}\":3200.0000000000000001}",
      preserve_number_repr=true,
    )
    let fractional = Json::object(Map([(key, Json::number(1.5))]))
    for body in [rounded, fractional] {
      try @moonredfish.parse_resource(uri, body).memory() catch {
        @moonredfish.InvalidResponse(_) => ()
        error => raise error
      } noraise {
        _ => fail("expected fractional \{key} to be rejected")
      }
    }
  }
}
