///|
test "system summary exposes the nullable logical processor count" {
  let uri = "/redfish/v1/Systems/Synthetic"
  let cases = [
    ("{\"Count\":2,\"LogicalProcessorCount\":64}", "64"),
    ("", "null"),
    ("null", "null"),
    ("{\"Count\":2}", "null"),
    ("{\"Count\":2,\"LogicalProcessorCount\":null}", "null"),
    ("{\"Count\":2,\"LogicalProcessorCount\":0}", "0"),
    (
      "{\"Count\":2,\"LogicalProcessorCount\":18446744073709551615}", "18446744073709551615",
    ),
    ("{\"Count\":2,\"LogicalProcessorCount\":-1}", "invalid"),
    ("{\"Count\":2,\"LogicalProcessorCount\":64.0}", "invalid"),
    ("{\"Count\":2,\"LogicalProcessorCount\":18446744073709551616}", "invalid"),
  ]
  for (summary, expected) in cases {
    let body = if summary == "" {
      "{}"
    } else {
      "{\"ProcessorSummary\":" + summary + "}"
    }
    let resource = @moonredfish.parse_resource(
      uri,
      @json.parse(body, preserve_number_repr=true),
    )
    let actual = try resource.system_info() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      system => {
        let physical = if summary == "" || summary == "null" {
          None
        } else {
          Some(2)
        }
        assert_eq(system.processor_count.value(), physical)
        let logical : @moonredfish.Field[UInt64] = system.logical_processor_count
        match logical {
          Missing => fail("expected a nullable logical processor count")
          Null => "null"
          Value(count) => count.to_string()
        }
      }
    }
    assert_eq(actual, expected)
  }
}
