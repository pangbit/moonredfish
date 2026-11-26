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
test "DIMM ranks and widths preserve independent reported integers" {
  let uri = "/redfish/v1/Systems/Synthetic/Memory/B"
  fn read(body : Json) -> @moonredfish.Memory raise @moonredfish.RedfishError {
    @moonredfish.parse_resource(uri, body).memory()
  }
  let full = read({ "RankCount": 2, "DataWidthBits": 64, "BusWidthBits": 72 })
  assert_true(
    full.rank_count() is Value(2L) &&
    full.data_width_bits() is Value(64L) &&
    full.bus_width_bits() is Value(72L),
  )
  let bus = read({ "RankCount": 0, "DataWidthBits": null, "BusWidthBits": 64 })
  assert_true(
    bus.rank_count() is Value(0L) &&
    bus.data_width_bits() is Null &&
    bus.bus_width_bits() is Value(64L),
  )
  let data = read({ "DataWidthBits": 32 })
  assert_true(
    data.rank_count() is Missing &&
    data.data_width_bits() is Value(32L) &&
    data.bus_width_bits() is Missing,
  )
  let zeros = read({ "RankCount": null, "DataWidthBits": 0, "BusWidthBits": 0 })
  assert_true(
    zeros.rank_count() is Null &&
    zeros.data_width_bits() is Value(0L) &&
    zeros.bus_width_bits() is Value(0L),
  )
}

///|
test "a fractional DIMM data width leaves its other measurements readable" {
  let dimm = @moonredfish.parse_resource(
    "/redfish/v1/Systems/Synthetic/Memory/A",
    { "RankCount": 1, "DataWidthBits": 63.5, "BusWidthBits": 72 },
  ).memory()
  try dimm.data_width_bits() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an integer data width")
  }
  assert_true(
    dimm.rank_count() is Value(1L) && dimm.bus_width_bits() is Value(72L),
  )
}

///|
test "DIMM connection coordinates keep zero independent of service location" {
  let uri = "/redfish/v1/Systems/Synthetic/Memory/B"
  let label : Json = {
    "PartLocation": { "ServiceLabel": "Controller 4 Channel 9" },
  }
  let dimm = @moonredfish.parse_resource(uri, {
    "Location": label,
    "MemoryLocation": {
      "Socket": 7,
      "MemoryController": 0,
      "Channel": 2,
      "Slot": 3,
    },
  }).memory()
  guard dimm.memory_location() is Value(position) else {
    fail("expected DIMM coordinates")
  }
  assert_true(
    position.socket is Value(7L) && position.memory_controller is Value(0L),
  )
  assert_true(position.channel is Value(2L) && position.slot is Value(3L))
  let partial = @moonredfish.parse_resource(uri, {
    "Location": label,
    "DeviceLocator": "DIMM A1",
    "MemoryLocation": { "Channel": null, "Slot": 0 },
  }).memory()
  guard partial.memory_location() is Value(p) else {
    fail("expected partial coordinates")
  }
  assert_true(p.socket is Missing && p.memory_controller is Missing)
  assert_true(p.channel is Null && p.slot is Value(0L))
  assert_true(
    @moonredfish.parse_resource(uri, {
      "Location": label,
      "DeviceLocator": "DIMM A1",
    })
    .memory()
    .memory_location()
    is Missing,
  )
}

///|
test "DIMM memory location preserves null, empty and all-zero coordinate objects" {
  let uri = "/redfish/v1/Systems/Synthetic/Memory/A"
  fn read(
    value : Json,
  ) -> @moonredfish.Field[@moonredfish.MemoryLocation] raise @moonredfish.RedfishError {
    @moonredfish.parse_resource(uri, { "MemoryLocation": value })
    .memory()
    .memory_location()
  }
  assert_true(read(Json::null()) is Null)
  guard read({}) is Value(empty) else {
    fail("expected the declared empty object")
  }
  assert_true(
    empty.socket is Missing &&
    empty.memory_controller is Missing &&
    empty.channel is Missing &&
    empty.slot is Missing,
  )
  guard read({ "Socket": 0, "MemoryController": 0, "Channel": 0, "Slot": 0 })
    is Value(zero) else {
    fail("expected all-zero coordinates")
  }
  assert_true(
    zero.socket is Value(0L) &&
    zero.memory_controller is Value(0L) &&
    zero.channel is Value(0L) &&
    zero.slot is Value(0L),
  )
  try read({ "Channel": "2" }) catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a JSON integer for Channel")
  }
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
