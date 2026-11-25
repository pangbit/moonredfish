///|
async test "an external consumer reads large exact volume capacity while the typed view stays strict" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/archive"
  for
    (digits, expected) in [
      ("9007199254740992", 9007199254740992L),
      ("9007199254740993", 9007199254740993L),
      ("9223372036854775807", 9223372036854775807L),
    ] {
    let body = @json.parse(
      "{\"CapacityBytes\":" + digits + ",\"RAIDType\":\"RAID5\"}",
      preserve_number_repr=true,
    )
    let client = @moonredfish.Client::from_inventory(Map([(uri, body)]))
    let raw = client.get(uri)
    assert_eq(raw.volume_capacity_bytes_exact().value(), Some(expected))
    try raw.volume() catch {
      @moonredfish.InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("legacy volume capacity should retain its exact Double bounds")
    }
  }
}

///|
test "the raw volume capacity reader separates zero null and absence and requires integer tokens" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/archive"
  for
    (body, expected) in [
      ("{}", "missing"),
      ("{\"CapacityBytes\":null}", "null"),
      ("{\"CapacityBytes\":0}", "0"),
      ("{\"CapacityBytes\":1048576}", "1048576"),
      ("{\"CapacityBytes\":-1}", "invalid"),
      ("{\"CapacityBytes\":1.0}", "invalid"),
      ("{\"CapacityBytes\":1e3}", "invalid"),
      ("{\"CapacityBytes\":\"42\"}", "invalid"),
      ("{\"CapacityBytes\":9223372036854775808}", "invalid"),
    ] {
    let json = @json.parse(body, preserve_number_repr=true)
    let raw = @moonredfish.parse_resource(uri, json)
    let actual = try raw.volume_capacity_bytes_exact() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      Missing => "missing"
      Null => "null"
      Value(n) => n.to_string()
    }
    assert_eq(actual, expected)
  }
  let normal = @moonredfish.parse_resource(uri, { "CapacityBytes": 536870912 })
  assert_eq(normal.volume().capacity_bytes.value(), Some(536870912.0))
}

///|
test "discarded large raw volume digits never become a claim of exact capacity" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/archive"
  let raw = @moonredfish.parse_resource(uri, {
    "CapacityBytes": Json::number(9007199254740993L.to_double()),
  })
  try raw.volume_capacity_bytes_exact() catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected an error without the original large integer token")
  }
}
