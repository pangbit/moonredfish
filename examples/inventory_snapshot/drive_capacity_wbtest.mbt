///|
async test "a snapshot consumer reads exact capacity from a known drive resource" {
  let uri = "/redfish/v1/Drives/archived"
  for
    (digits, expected) in [
      ("9007199254740992", 9007199254740992L),
      ("9007199254740993", 9007199254740993L),
      ("9223372036854775807", 9223372036854775807L),
    ] {
    let json = @json.parse(
      "{\"CapacityBytes\":" + digits + ",\"BlockSizeBytes\":4096}",
      preserve_number_repr=true,
    )
    let client = @moonredfish.Client::from_inventory(Map([(uri, json)]))
    let resource = client.get(uri)
    let readings = resource.drive_measurements()
    assert_eq(readings.capacity_bytes_exact().value(), Some(expected))
    assert_eq(readings.block_size_bytes().value(), Some(4096L))
    let legacy_capacity = try readings.capacity_bytes() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      _ => "accepted"
    }
    let typed_drive = try resource.drive() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      _ => "accepted"
    }
    assert_eq((legacy_capacity, typed_drive), ("invalid", "invalid"))
  }
}

///|
test "exact capacity keeps field presence and only accepts nonnegative integer tokens" {
  let uri = "/redfish/v1/Drives/archived"
  for
    (body, expected) in [
      ("{}", "missing"),
      ("{\"CapacityBytes\":null}", "null"),
      ("{\"CapacityBytes\":0}", "0"),
      ("{\"CapacityBytes\":1048576}", "1048576"),
      ("{\"CapacityBytes\":-1}", "invalid"),
      ("{\"CapacityBytes\":1.0}", "invalid"),
      ("{\"CapacityBytes\":1e3}", "invalid"),
      ("{\"CapacityBytes\":1.0000000000000001}", "invalid"),
      ("{\"CapacityBytes\":\"42\"}", "invalid"),
      ("{\"CapacityBytes\":9223372036854775808}", "invalid"),
    ] {
    let json = @json.parse(body, preserve_number_repr=true)
    let resource = @moonredfish.parse_resource(uri, json)
    let actual = try
      resource.drive_measurements().capacity_bytes_exact()
    catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      Missing => "missing"
      Null => "null"
      Value(amount) => amount.to_string()
    }
    assert_eq(actual, expected)
  }
  let ordinary = @moonredfish.parse_resource(
    uri,
    @json.parse("{\"CapacityBytes\":1e3}", preserve_number_repr=true),
  )
  assert_eq(ordinary.drive().capacity_bytes.value(), Some(1000.0))
}

///|
test "exact capacity rejects a rounded Double without original digits" {
  let uri = "/redfish/v1/Drives/archived"
  let resource = @moonredfish.parse_resource(uri, {
    "CapacityBytes": Json::number(9007199254740993L.to_double()),
  })
  let rejected = try
    resource.drive_measurements().capacity_bytes_exact()
  catch {
    @moonredfish.InvalidResponse(_) => true
    error => raise error
  } noraise {
    _ => false
  }
  assert_true(rejected)
}
