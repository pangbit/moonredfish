///|
async test "system memory domains retain readable members across pages without reading DIMMs or chunks" {
  let system = "/redfish/v1/Systems/host"
  let catalog = system + "/Domains"
  let next = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let last = catalog + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let replay = Client::from_inventory(
    Map([
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "MemorySizeMiB": 65536,
          "MemoryChunks": link(first + "/Chunks"),
        },
      ),
      (last, { "Id": "A", "MemorySizeMiB": 0 }),
    ]),
  )
  let seen = []
  let client = {
    ..replay,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, uri, headers, budget) => {
      seen.push(uri)
      (replay.resource_get)(c, uri, headers, budget)
    },
  }
  let owner = parse_resource(system, {
    "Memory": link(system + "/Memory"),
    "MemoryDomains": link(catalog),
  }).system_info()
  let result = owner.memory_domains(client)
  guard result.items is Value([b, a]) else {
    fail("expected two readable domains")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_true(
    b.memory_size_mib is Value(65536L) && a.memory_size_mib is Value(0L),
  )
  assert_true(
    result.failures.length() == 1 &&
    result.failures.get(missing) is Some(HttpStatus(404)),
  )
  assert_eq(seen, [catalog, next, first, missing, last])
  seen.clear()
  let undeclared : Array[Json] = [
    { "Memory": link(system + "/Memory") },
    { "Memory": link(system + "/Memory"), "MemoryDomains": null },
  ]
  for body in undeclared {
    let domains = parse_resource(system, body)
      .system_info()
      .memory_domains(client)
    assert_true(domains.items is Null && domains.failures.is_empty())
  }
  assert_true(seen.is_empty())
}

///|
test "memory domain capacity distinguishes omission and null" {
  let uri = "/redfish/v1/Systems/host/Domains/B"
  assert_true(
    parse_resource(uri, {}).memory_domain().memory_size_mib is Missing,
  )
  assert_true(
    parse_resource(uri, { "MemorySizeMiB": null }).memory_domain().memory_size_mib
    is Null,
  )
}
