///|
fn paged_dimm_client(
  requests : Array[String],
  middle_page_missing~ : Bool = false,
) -> Client raise RedfishError {
  let systems = "/redfish/v1/Systems"
  let host = systems + "/demo"
  let page = host + "/Memory"
  let middle = page + "?cursor=middle"
  let last = page + "?cursor=last"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  let routes : Map[String, Json] = Map([
    ("/redfish/v1/", { "Systems": link(systems) }),
    (systems, { "Members": [link(host)] }),
    (host, { "Id": "demo", "Memory": link(page) }),
    (
      page,
      {
        "Members": [link(page + "/A"), link(page + "/B")],
        "Members@odata.nextLink": @json.to_json(middle),
      },
    ),
    (last, { "Members": [link(page + "/E")] }),
    (page + "/A", { "Id": "A", "CapacityMiB": 8192 }),
    (page + "/C", { "Id": "C", "CapacityMiB": 16384 }),
    (page + "/E", { "Id": "E", "CapacityMiB": 32768 }),
  ])
  if !middle_page_missing {
    routes[middle] = {
      "Members": [link(page + "/C"), link(page + "/D")],
      "Members@odata.nextLink": @json.to_json(last),
    }
  }
  let snapshot = Client::from_inventory(routes)
  {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      requests.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
}

///|
async test "two missing DIMMs on different pages retain the other slots in service order" {
  let requests = []
  let client = paged_dimm_client(requests)
  guard client.systems() is [system] else { fail("expected one system") }
  let page = system.link("Memory").unwrap()
  let pages = [page, page + "?cursor=middle", page + "?cursor=last"]
  requests.clear()
  let result = system.system_info().memory(client)
  guard result.items is Value(slots) else { fail("expected readable DIMMs") }
  assert_eq(slots.map(slot => (slot.resource.uri, slot.capacity_mib.value())), [
    (page + "/A", Some(8192.0)),
    (page + "/C", Some(16384.0)),
    (page + "/E", Some(32768.0)),
  ])
  assert_eq(result.failures.length(), 2)
  for failed in [page + "/B", page + "/D"] {
    assert_true(result.failures.get(failed) is Some(HttpStatus(404)))
  }
  let expected_requests = pages +
    ["A", "B", "C", "D", "E"].map(id => page + "/" + id)
  assert_eq(requests, expected_requests)
  requests.clear()
  let (with_diagnostic, page_diagnostic) = system
    .system_info()
    .memory_with_page_diagnostic(client)
  assert_true(page_diagnostic is None)
  assert_eq(with_diagnostic.failures.length(), 2)
  assert_eq(requests, expected_requests)
  requests.clear()
  try client.memory(system) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict reader to stop at DIMM B")
  }
  assert_eq(requests, pages + [page + "/A", page + "/B"])
}

///|
async test "an unreadable middle DIMM page preserves earlier member results and marks the collection incomplete" {
  let requests = []
  let client = paged_dimm_client(requests, middle_page_missing=true)
  guard client.systems() is [system] else { fail("expected one system") }
  let page = system.link("Memory").unwrap()
  let middle = page + "?cursor=middle"
  requests.clear()
  let result = system.system_info().memory(client)
  guard result.items is Value([slot]) else { fail("expected only DIMM A") }
  assert_eq(slot.resource.uri, page + "/A")
  assert_eq(slot.capacity_mib.value(), Some(8192.0))
  assert_eq(result.failures.length(), 2)
  assert_true(result.failures.get(page) is Some(HttpStatus(404)))
  assert_true(result.failures.get(page + "/B") is Some(HttpStatus(404)))
  assert_eq(requests, [page, middle, page + "/A", page + "/B"])
  requests.clear()
  let (opted, diagnostic) = system
    .system_info()
    .memory_with_page_diagnostic(client)
  guard diagnostic is Some(failure) else { fail("expected a page diagnostic") }
  assert_eq(failure.page_number, 2)
  assert_eq(failure.path, Some(page))
  assert_eq(failure.reason, "HTTP 404")
  assert_true(opted.failures.get(page) is Some(HttpStatus(404)))
  assert_true(opted.failures.get(page + "/B") is Some(HttpStatus(404)))
  guard opted.items is Value([kept]) else { fail("expected the readable DIMM") }
  assert_eq(kept.resource.uri, slot.resource.uri)
  assert_eq(requests, [page, middle, page + "/A", page + "/B"])
  requests.clear()
  try client.memory(system) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict reader to stop at the middle page")
  }
  assert_eq(requests, [page, middle])
}

///|
async test "detailed page and member 404s retain the collection and member keys" {
  let snapshot = paged_dimm_client([], middle_page_missing=true)
  let client = { ..snapshot, detailed_errors: true, }
  guard client.systems() is [host] else { fail("expected one system") }
  let page = host.link("Memory").unwrap()
  let result = host.system_info().memory(client)
  guard result.collection_error() is Some(Failures(errors)) else {
    fail("expected collection and member errors")
  }
  assert_eq(errors.length(), 2)
  for key in [page, page + "/B"] {
    guard errors.get(key) is Some(DetailedHttpStatus(info)) else {
      fail("expected detailed HTTP error")
    }
    assert_eq(info.status, 404)
    assert_eq(info.code, None)
    assert_true(info.message_ids.is_empty())
  }
}

///|
async test "a page-limit diagnostic identifies the next page without requesting it" {
  let requests = []
  let snapshot = paged_dimm_client(requests)
  let client = { ..snapshot, max_pages: 1, }
  guard client.systems() is [host] else { fail("expected one system") }
  let page = host.link("Memory").unwrap()
  requests.clear()
  let (result, diagnostic) = host
    .system_info()
    .memory_with_page_diagnostic(client)
  guard diagnostic is Some(failure) else {
    fail("expected the page-limit diagnostic")
  }
  assert_eq(failure.page_number, 2)
  assert_eq(failure.path, Some(page))
  assert_eq(failure.reason, "page limit")
  assert_true(result.failures.get(page) is Some(PageLimit))
  assert_eq(requests, [page, page + "/A", page + "/B"])
}

///|
async test "requiring Members arrays adds a page diagnostic without changing default reads" {
  let first = "/redfish/v1/Systems/demo/Memory"
  let next_path = first + "/Pages/next"
  let next = next_path + "?cursor=opaque"
  let dimm = first + "/A"
  let requests = []
  let snapshot = Client::from_inventory(
    Map([
      (
        first,
        {
          "Members": [{ "@odata.id": Json::string(dimm) }],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": null }),
      (dimm, { "CapacityMiB": 8192 }),
    ]),
  )
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      requests.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let (ordinary, ordinary_page) = client.get_collection_objects_with_page_diagnostic(
    first,
    Resource::memory,
  )
  assert_true(ordinary.failures.is_empty() && ordinary_page is None)
  let expected_calls = [first, next, dimm]
  assert_eq(requests, expected_calls)
  requests.clear()

  let (strict, strict_page) = client.get_collection_objects_with_page_diagnostic(
    first,
    Resource::memory,
    require_members_array=true,
  )
  assert_eq(requests, expected_calls)
  guard strict.items is Value([kept]) else {
    fail("readable earlier controls were hidden")
  }
  assert_eq(kept.resource.uri, dimm)
  assert_true(strict.failures.get(first) is Some(InvalidResponse(_)))
  guard strict_page is Some(page) else {
    fail("expected opt-in page diagnostic")
  }
  assert_eq(
    (page.page_number, page.path, page.reason),
    (2, Some(next_path), "invalid response"),
  )
}
