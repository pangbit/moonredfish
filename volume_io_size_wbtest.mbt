///|
test "volume optimum I/O size preserves nullable signed integers" {
  let uri = "/redfish/v1/Volumes/Synthetic"
  let cases = [
    ("{}", "null"),
    ("{\"OptimumIOSizeBytes\":null}", "null"),
    ("{\"OptimumIOSizeBytes\":0}", "0"),
    ("{\"OptimumIOSizeBytes\":131072}", "131072"),
    ("{\"OptimumIOSizeBytes\":9007199254740993}", "9007199254740993"),
    ("{\"OptimumIOSizeBytes\":9223372036854775807}", "9223372036854775807"),
    ("{\"OptimumIOSizeBytes\":9223372036854775808}", "invalid"),
    ("{\"OptimumIOSizeBytes\":131072.0}", "invalid"),
    ("{\"OptimumIOSizeBytes\":\"131072\"}", "invalid"),
  ]
  for (body, expected) in cases {
    let resource = parse_resource(uri, decode_json(@utf8.encode(body)))
    let actual = try resource.volume() catch {
      InvalidResponse(_) => "invalid"
      error => raise error
    } noraise {
      volume =>
        match volume.optimum_io_size_bytes {
          Missing => fail("expected a nullable volume I/O size")
          Null => "null"
          Value(size) => size.to_string()
        }
    }
    assert_eq(actual, expected)
  }
}

///|
async test "a linked volume retains the exact optimum I/O size" {
  let client = Client::new("https://127.0.0.1")
  let page = "/redfish/v1/Systems/Synthetic/Storage/1/Volumes"
  let volume_uri = page + "/stripe"
  let requests : Array[String] = []
  let result = client.collect_typed_resources(
    page,
    Resource::volume,
    (uri, _) => {
      requests.push(uri)
      let body = if uri == page {
        "{\"Members\":[{\"@odata.id\":\"" + volume_uri + "\"}]}"
      } else if uri == volume_uri {
        "{\"Id\":\"stripe\",\"BlockSizeBytes\":4096,\"OptimumIOSizeBytes\":9007199254740993}"
      } else {
        fail("unexpected volume fixture request")
      }
      parse_resource(uri, decode_json(@utf8.encode(body)))
    },
    "inline resource reports extended error information",
    [],
  )
  guard result.items is Value([volume]) else {
    fail("expected one linked volume")
  }
  assert_eq(volume.resource.id, Some("stripe"))
  assert_eq(volume.optimum_io_size_bytes.value(), Some(9007199254740993L))
  assert_true(result.failures.is_empty())
  assert_eq(requests, [page, volume_uri])
}
