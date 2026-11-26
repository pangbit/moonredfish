///|
async test "domain and chunk inventory each follow one declared collection and retain partial results" {
  let system = "/redfish/v1/Systems/host"
  let catalog = system + "/Domains"
  let next = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let last = catalog + "/A"
  let chunks = first + "/Chunks"
  let chunk_page = chunks + "?cursor=more"
  let high = chunks + "/high"
  let offline = chunks + "/offline"
  let low = chunks + "/low"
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
        { "Id": "B", "MemorySizeMiB": 65536, "MemoryChunks": link(chunks) },
      ),
      (last, { "Id": "A", "MemorySizeMiB": 0 }),
      (
        chunks,
        {
          "Members": [link(high), link(offline)],
          "Members@odata.nextLink": Json::string(chunk_page),
        },
      ),
      (chunk_page, { "Members": [link(low)] }),
      (high, { "Id": "high", "MemoryChunkSizeMiB": 4096 }),
      (
        low,
        {
          "Id": "low",
          "InterleaveSets": [
            { "Memory": link(system + "/Memory/2"), "SizeMiB": 2048 },
            { "Memory": link(system + "/Memory/1"), "SizeMiB": 1024 },
          ],
        },
      ),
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
  let blocks = b.memory_chunks(client)
  guard blocks.items is Value([h, l]) else {
    fail("expected two readable chunks")
  }
  assert_eq([h.resource.uri, l.resource.uri], [high, low])
  assert_true(h.size_mib is Value(4096L) && l.size_mib is Missing)
  assert_true(
    blocks.failures.length() == 1 &&
    blocks.failures.get(offline) is Some(HttpStatus(404)),
  )
  assert_eq(seen, [chunks, chunk_page, high, offline, low])
  seen.clear()
  guard l.interleave_sets() is Value([Value(first_set), Value(second_set)]) else {
    fail("expected two reported interleave entries")
  }
  assert_eq(first_set.memory_uri.value(), Some(system + "/Memory/2"))
  assert_eq(second_set.memory_uri.value(), Some(system + "/Memory/1"))
  assert_true(
    first_set.size_mib is Value(2048L) && second_set.size_mib is Value(1024L),
  )
  assert_true(l.size_mib is Missing && h.interleave_sets() is Missing)
  assert_true(seen.is_empty())
  let none = a.memory_chunks(client)
  assert_true(none.items is Null && none.failures.is_empty())
  assert_true(seen.is_empty())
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
test "reported domain and chunk status fields retain their own presence and text" {
  let domain_uri = "/redfish/v1/Systems/host/Domains/B"
  let chunk_uri = domain_uri + "/Chunks/low"
  let declared = parse_resource(domain_uri, {
    "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Warning" },
    "AllowsMirroring": true,
  }).memory_domain()
  let saved_chunk = parse_resource(chunk_uri, {
    "Status": { "State": "Disabled", "Health": "Critical" },
    "IsMirrorEnabled": false,
  }).memory_chunk()
  guard declared.status is Value(domain) && saved_chunk.status is Value(chunk) else {
    fail("expected the two reported status objects")
  }
  assert_true(
    domain.state is Value("Enabled") &&
    domain.health is Value("OK") &&
    domain.health_rollup is Value("Warning"),
  )
  assert_true(
    chunk.state is Value("Disabled") &&
    chunk.health is Value("Critical") &&
    chunk.health_rollup is Missing,
  )
  for
    status in [
      parse_resource(domain_uri, { "AllowsSparing": true }).memory_domain().status,
      parse_resource(chunk_uri, { "IsMirrorEnabled": true }).memory_chunk().status,
    ] {
    assert_true(status is Missing)
  }
  for
    status in [
      parse_resource(domain_uri, { "Status": null }).memory_domain().status,
      parse_resource(chunk_uri, { "Status": null }).memory_chunk().status,
    ] {
    assert_true(status is Null)
  }
  let partial : Json = { "Status": { "State": "FutureState", "Health": null } }
  for
    status in [
      parse_resource(domain_uri, partial).memory_domain().status,
      parse_resource(chunk_uri, partial).memory_chunk().status,
    ] {
    guard status is Value(s) else { fail("expected the partial status") }
    assert_true(
      s.state is Value("FutureState") &&
      s.health is Null &&
      s.health_rollup is Missing,
    )
  }
}

///|
test "domain capabilities leave unreported chunk flags missing" {
  let domain_uri = "/redfish/v1/Systems/host/Domains/B"
  let domain = parse_resource(domain_uri, {
    "AllowsMirroring": true,
    "AllowsSparing": true,
  }).memory_domain()
  assert_true(
    domain.allows_mirroring() is Value(true) &&
    domain.allows_sparing() is Value(true),
  )
  let high = parse_resource(domain_uri + "/Chunks/high", {
    "IsMirrorEnabled": false,
  }).memory_chunk()
  let low = parse_resource(domain_uri + "/Chunks/low", { "IsSpare": false }).memory_chunk()
  assert_true(
    high.is_mirror_enabled() is Value(false) && high.is_spare() is Missing,
  )
  assert_true(
    low.is_mirror_enabled() is Missing && low.is_spare() is Value(false),
  )
}

///|
test "memory protection booleans preserve null and opposite values independently" {
  let uri = "/redfish/v1/Systems/host/Domains/A"
  let domain = parse_resource(uri, {
    "AllowsMirroring": false,
    "AllowsSparing": true,
  }).memory_domain()
  let chunk = parse_resource(uri + "/Chunks/1", {
    "IsMirrorEnabled": true,
    "IsSpare": false,
  }).memory_chunk()
  assert_true(
    domain.allows_mirroring() is Value(false) &&
    domain.allows_sparing() is Value(true),
  )
  assert_true(
    chunk.is_mirror_enabled() is Value(true) && chunk.is_spare() is Value(false),
  )
  let partial_domain = parse_resource(uri, { "AllowsSparing": null }).memory_domain()
  let partial_chunk = parse_resource(uri + "/Chunks/2", {
    "IsMirrorEnabled": null,
  }).memory_chunk()
  assert_true(
    partial_domain.allows_mirroring() is Missing &&
    partial_domain.allows_sparing() is Null,
  )
  assert_true(
    partial_chunk.is_mirror_enabled() is Null &&
    partial_chunk.is_spare() is Missing,
  )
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

///|
test "chunk media location preserves the declaration independently of interleave links" {
  let chunk_uri = "/redfish/v1/Systems/host/Domains/B/Chunks/low"
  let sets : Json = [
    { "Memory": { "@odata.id": "/redfish/v1/Systems/host/Memory/1" } },
  ]
  for text in ["Local", "Remote", "Mixed", "VendorFuture", " Mixed ", ""] {
    let chunk = parse_resource(chunk_uri, {
      "MediaLocation": Json::string(text),
      "InterleaveSets": sets,
    }).memory_chunk()
    assert_eq(chunk.media_location().value(), Some(text))
  }
  let omitted = parse_resource(chunk_uri, { "InterleaveSets": sets }).memory_chunk()
  let unset = parse_resource(chunk_uri, {
    "MediaLocation": null,
    "InterleaveSets": sets,
  }).memory_chunk()
  assert_true(
    omitted.media_location() is Missing && unset.media_location() is Null,
  )
}

///|
test "memory chunk capacity preserves explicit zero and null" {
  let path = "/redfish/v1/Systems/host/Domains/B/Chunks/high"
  let zero = parse_resource(path, { "MemoryChunkSizeMiB": 0 }).memory_chunk()
  let null_size = parse_resource(path, { "MemoryChunkSizeMiB": null }).memory_chunk()
  assert_true(zero.size_mib is Value(0L) && null_size.size_mib is Null)
}

///|
test "interleave entries distinguish missing, null, empty and zero declarations" {
  let uri = "/redfish/v1/Systems/host/Domains/B/Chunks/low"
  fn parse(
    body : Json,
  ) -> Field[Array[Field[MemoryInterleaveSet]]] raise RedfishError {
    parse_resource(uri, body).memory_chunk().interleave_sets()
  }
  assert_true(parse({}) is Missing)
  assert_true(parse({ "InterleaveSets": null }) is Null)
  assert_true(parse({ "InterleaveSets": [] }) is Value([]))
  guard parse({
      "InterleaveSets": [
        null,
        {},
        { "Memory": null, "SizeMiB": 0 },
        { "SizeMiB": null },
      ],
    })
    is Value([Null, Value(empty), Value(zero), Value(unreported)]) else {
    fail("expected four entries in order")
  }
  assert_true(empty.memory_uri is Missing && empty.size_mib is Missing)
  assert_true(zero.memory_uri is Null && zero.size_mib is Value(0L))
  assert_true(unreported.memory_uri is Missing && unreported.size_mib is Null)
}
