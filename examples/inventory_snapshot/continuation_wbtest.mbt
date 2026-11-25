///|
// Use the unchanged, complete input to Client::from_inventory. Its missing routes
// produce a 404. This helper only inspects that map and issues no requests.
fn[T] missing_snapshot_continuation(
  snapshot : Map[String, Json],
  collection_uri : String,
  result : @moonredfish.TypedCollection[T],
) -> String? {
  guard result.failures.get(collection_uri)
    is Some(@moonredfish.HttpStatus(404)) else {
    return None
  }
  let mut uri = collection_uri
  let seen : Map[String, Bool] = Map([])
  while !seen.contains(uri) {
    seen[uri] = true
    guard snapshot.get(uri) is Some(body) else { return None }
    let page = @moonredfish.parse_collection(body) catch { _ => return None }
    guard page.next_link is Some(next) else { return None }
    if !snapshot.contains(next) {
      return Some(next)
    }
    uri = next
  }
  None
}

///|
async test "a retained inventory snapshot identifies different continuations behind the same collection 404" {
  let system = "/redfish/v1/Systems/node"
  for route in ["/Memory/Pages/A", "/Memory/Pages/B"] {
    let snapshot = inventory_snapshot()
    let memory = system + "/Memory"
    let second = memory + "?cursor=next"
    let missing_path = system + route
    let missing = missing_path + "?cursor=private-context"
    snapshot[memory] = {
      "Members": [link(memory + "/dimm0"), link(memory + "/unavailable")],
      "Members@odata.nextLink": @json.to_json(second),
    }
    snapshot[second] = {
      "Members": [],
      "Members@odata.nextLink": @json.to_json(missing),
    }
    let client = @moonredfish.Client::from_inventory(snapshot)
    let host = client.get(system)
    let advertised = host.link("Memory").unwrap()
    let (result, diagnostic) = host
      .system_info()
      .memory_with_page_diagnostic(client)
    guard diagnostic is Some(failure) else {
      fail("expected the failed collection page")
    }
    assert_eq(failure.page_number, 3)
    assert_eq(failure.path, Some(missing_path))
    assert_eq(failure.reason, "HTTP 404")
    guard result.items is Value([slot]) else {
      fail("expected the readable DIMM")
    }
    assert_eq(slot.resource.uri, memory + "/dimm0")
    assert_eq(result.failures.length(), 2)
    assert_true(
      result.failures.get(advertised) is Some(@moonredfish.HttpStatus(404)),
    )
    assert_true(
      result.failures.get(memory + "/unavailable")
      is Some(@moonredfish.HttpStatus(404)),
    )
    assert_eq(
      missing_snapshot_continuation(snapshot, advertised, result),
      Some(missing),
    )
  }
}

///|
async test "a member 404 or a missing first page supplies no failed continuation" {
  let system = "/redfish/v1/Systems/node"
  let memory = system + "/Memory"
  for first_page_missing in [false, true] {
    let snapshot = inventory_snapshot()
    if first_page_missing {
      snapshot.remove(memory)
    } else {
      snapshot[memory] = collection([memory + "/unavailable"])
    }
    let client = @moonredfish.Client::from_inventory(snapshot)
    let host = client.get(system)
    let advertised = host.link("Memory").unwrap()
    let (result, diagnostic) = host
      .system_info()
      .memory_with_page_diagnostic(client)
    if first_page_missing {
      guard diagnostic is Some(failure) else {
        fail("expected a failed starting page")
      }
      assert_eq(failure.page_number, 1)
      assert_eq(failure.path, Some(advertised))
    } else {
      assert_true(diagnostic is None)
    }
    let failed = if first_page_missing {
      advertised
    } else {
      memory + "/unavailable"
    }
    assert_true(
      result.failures.get(failed) is Some(@moonredfish.HttpStatus(404)),
    )
    assert_eq(missing_snapshot_continuation(snapshot, advertised, result), None)
  }
}

///|
async test "an opaque skiptoken is used verbatim for snapshot lookup and missing-page diagnostics" {
  let system = "/redfish/v1/Systems/node"
  let memory = system + "/Memory"
  let next = "/redfish/v1/Systems/node/Memory?$skiptoken=A%2BB%2FC%3D"
  let first_dimm = memory + "/dimm0"
  let next_dimm = memory + "/dimm1"
  for page_present in [true, false] {
    let snapshot = inventory_snapshot()
    snapshot[memory] = {
      "Members": [link(first_dimm)],
      "Members@odata.nextLink": @json.to_json(next),
    }
    snapshot[next_dimm] = { "Id": "dimm1", "DeviceLocator": "A2" }
    if page_present {
      snapshot[next] = collection([next_dimm])
    }
    let client = @moonredfish.Client::from_inventory(snapshot)
    let host = client.get(system)
    let result = host.system_info().memory(client)
    guard result.items is Value(slots) else { fail("expected readable DIMMs") }
    let uris = slots.map(slot => slot.resource.uri)
    let missing = missing_snapshot_continuation(snapshot, memory, result)
    if page_present {
      assert_eq(uris, [first_dimm, next_dimm])
      assert_true(result.failures.is_empty())
      assert_eq(missing, None)
    } else {
      assert_eq(uris, [first_dimm])
      assert_eq(result.failures.length(), 1)
      assert_true(
        result.failures.get(memory) is Some(@moonredfish.HttpStatus(404)),
      )
      assert_eq(missing, Some(next))
    }
  }
}
