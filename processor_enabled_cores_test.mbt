///|
test "processor exposes the nullable enabled-core count separately" {
  let uri = "/redfish/v1/Systems/Synthetic/Processors/CPU1"
  let prefix = "{\"Model\":\"Synthetic processor\",\"TotalCores\":32"
  let cases = [
    (",\"TotalEnabledCores\":24", "24"),
    ("", "null"),
    (",\"TotalEnabledCores\":null", "null"),
    (",\"TotalEnabledCores\":0", "0"),
    (",\"TotalEnabledCores\":2147483648", "2147483648"),
    (",\"TotalEnabledCores\":24.0", "invalid"),
    (",\"TotalEnabledCores\":\"24\"", "invalid"),
    (",\"TotalEnabledCores\":9223372036854775808", "invalid"),
  ]
  for (suffix, expected) in cases {
    let body = @json.parse(prefix + suffix + "}", preserve_number_repr=true)
    let resource = @moonredfish.parse_resource(uri, body)
    let actual = try resource.processor() catch {
      @moonredfish.InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      processor => {
        assert_eq(processor.model.value(), Some("Synthetic processor"))
        assert_eq(processor.total_cores.value(), Some(32))
        let count : @moonredfish.Field[Int64] = processor.total_enabled_cores
        match count {
          Missing => fail("expected a nullable enabled-core count")
          Null => "null"
          Value(enabled) => enabled.to_string()
        }
      }
    }
    assert_eq(actual, expected)
  }
}
