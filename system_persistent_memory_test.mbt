///|
test "system memory summary exposes nullable persistent GiB separately" {
  let uri = "/redfish/v1/Systems/Synthetic"
  let cases = [
    (
      "{\"TotalSystemMemoryGiB\":192.5,\"TotalSystemPersistentMemoryGiB\":32.25}",
      "32.25",
    ),
    ("", "null"),
    ("null", "null"),
    ("{\"TotalSystemMemoryGiB\":192.5}", "null"),
    (
      "{\"TotalSystemMemoryGiB\":192.5,\"TotalSystemPersistentMemoryGiB\":null}",
      "null",
    ),
    (
      "{\"TotalSystemMemoryGiB\":192.5,\"TotalSystemPersistentMemoryGiB\":0}", "0",
    ),
    (
      "{\"TotalSystemMemoryGiB\":192.5,\"TotalSystemPersistentMemoryGiB\":\"32.25\"}",
      "invalid",
    ),
    (
      "{\"TotalSystemMemoryGiB\":192.5,\"TotalSystemPersistentMemoryGiB\":true}",
      "invalid",
    ),
  ]
  for (summary, expected) in cases {
    let body = if summary == "" {
      "{}"
    } else {
      "{\"MemorySummary\":" + summary + "}"
    }
    let resource = @moonredfish.parse_resource(
      uri,
      @json.parse(body, preserve_number_repr=true),
    )
    try resource.system_info() catch {
      @moonredfish.InvalidResponse(_) => assert_eq(expected, "invalid")
      error => raise error
    } noraise {
      system => {
        let volatile_capacity = if summary == "" || summary == "null" {
          None
        } else {
          Some(192.5)
        }
        assert_eq(system.total_memory_gib.value(), volatile_capacity)
        let persistent : @moonredfish.Field[Double] = system.total_persistent_memory_gib
        match persistent {
          Missing => fail("expected nullable persistent memory capacity")
          Null => assert_eq(expected, "null")
          Value(gib) => {
            guard @json.parse(expected) is Number(expected_gib, ..) else {
              fail("expected numeric persistent memory capacity")
            }
            assert_eq(gib, expected_gib)
          }
        }
      }
    }
  }
}
