///|
fn system_compute_fixture(
  requests : Array[String],
  missing? : String,
) -> Client raise RedfishError {
  let systems = "/redfish/v1/Systems"
  let node = systems + "/node-4"
  let processors = node + "/Processors"
  let memory = node + "/Memory"
  let next = processors + "?$skip=2"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  let bodies : Map[String, Json] = Map([
    ("/redfish/v1/", { "Systems": link(systems) }),
    (systems, { "Members": [link(node)] }),
    (
      node,
      {
        "Id": "node-4",
        "AssetTag": "NODE-4",
        "Processors": link(processors),
        "Memory": link(memory),
      },
    ),
    (
      processors,
      {
        "Members": [link(processors + "/7"), link(processors + "/5")],
        "Members@odata.nextLink": @json.to_json(next),
      },
    ),
    (next, { "Members": [link(processors + "/2"), link(processors + "/gpu")] }),
    (
      processors + "/7",
      {
        "Id": "7",
        "ProcessorType": "CPU",
        "Model": "Demo 24",
        "Socket": "Socket 7",
        "Location": {
          "PartLocation": { "ServiceLabel": " CPU bay 7 " },
          "PartLocationContext": "Rear board",
        },
        "TotalCores": 24,
      },
    ),
    (
      processors + "/5",
      {
        "Id": "5",
        "ProcessorType": "CPU",
        "Model": "Demo 16",
        "Socket": "Socket 5",
        "TotalCores": 16,
      },
    ),
    (
      processors + "/2",
      { "Id": "2", "ProcessorType": "CPU", "Model": "Demo 8", "TotalCores": 8 },
    ),
    (
      processors + "/gpu",
      {
        "Id": "gpu",
        "ProcessorType": "GPU",
        "Model": "Demo Graphics",
        "TotalCores": 32,
      },
    ),
    (memory, { "Members": [link(memory + "/B"), link(memory + "/A")] }),
    (
      memory + "/B",
      {
        "Id": "B",
        "DeviceLocator": "DIMM B1",
        "MemoryLocation": { "Slot": 3, "Socket": 7 },
        "Links": {
          "Processors": [
            link(processors + "/2"),
            link(processors + "/5"),
            link(processors + "/7"),
          ],
        },
        "Location": {
          "PartLocation": { "ServiceLabel": "B blue" },
          "PartLocationContext": "Front riser",
        },
        "CapacityMiB": 32768,
      },
    ),
    (
      memory + "/A",
      {
        "Id": "A",
        "DeviceLocator": "DIMM A1",
        "MemoryLocation": { "Slot": 1, "Socket": 7 },
        "CapacityMiB": 16384,
      },
    ),
  ])
  let replies = Map([])
  for uri, body in bodies {
    replies[uri] = if Some(uri) == missing {
      (404, "{}")
    } else {
      (200, body.stringify())
    }
  }
  drive_volume_fixture(replies, requests)
}

///|
async test "DIMM processor links retain readable members and exclude unlinked system CPUs" {
  let node = "/redfish/v1/Systems/node-4"
  let cpu = node + "/Processors"
  let requests = []
  let client = system_compute_fixture(requests, missing=cpu + "/5")
  let b = client.get(node + "/Memory/B").memory()
  let a = client.get(node + "/Memory/A").memory()
  requests.clear()
  assert_true(a.processor_uris() is Missing)
  let none = a.processors(client)
  assert_true(none.items is Null && none.failures.is_empty())
  let expected = [cpu + "/2", cpu + "/5", cpu + "/7"]
  assert_eq(b.processor_uris().value(), Some(expected))
  assert_true(requests.is_empty())
  let found = b.processors(client)
  guard found.items is Value([first, last]) else {
    fail("expected two readable processors")
  }
  assert_eq([first.resource.uri, last.resource.uri], [cpu + "/2", cpu + "/7"])
  assert_true(first.model is Value("Demo 8") && last.model is Value("Demo 24"))
  assert_true(
    found.failures.length() == 1 &&
    found.failures.get(cpu + "/5") is Some(HttpStatus(404)),
  )
  assert_eq(requests, expected)
}

///|
async test "null and empty DIMM processor declarations make no requests" {
  let calls = []
  let client = system_compute_fixture(calls)
  let path = "/redfish/v1/Systems/node-4/Memory/B"
  let nulls = parse_resource(path, { "Links": { "Processors": null } }).memory()
  let empty = parse_resource(path, { "Links": { "Processors": [] } }).memory()
  assert_true(
    nulls.processor_uris() is Null && empty.processor_uris() is Value([]),
  )
  for dimm in [nulls, empty] {
    let result = dimm.processors(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(calls.is_empty())
}

///|
async test "adapter processor inventory follows only its declared collection" {
  let adapter = "/redfish/v1/Chassis/enclosure/NetworkAdapters/io"
  let page = adapter + "/Offload"
  let next = page + "?$skip=2"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  let first : Json = {
    "Members": [link(page + "/Z"), link(page + "/M")],
    "Members@odata.nextLink": @json.to_json(next),
  }
  let second : Json = { "Members": [link(page + "/A")] }
  let calls = []
  let client = drive_volume_fixture(
    Map([
      (page, (200, first.stringify())),
      (next, (200, second.stringify())),
      (page + "/Z", (200, "{\"Id\":\"Z\"}")),
      (page + "/M", (404, "{}")),
      (page + "/A", (200, "{\"Id\":\"A\"}")),
    ]),
    calls,
  )
  let controllers : Json = [{ "FirmwarePackageVersion": "demo" }]
  let undeclared : Array[Json] = [
    { "Controllers": controllers },
    { "Processors": null, "Controllers": controllers },
  ]
  for body in undeclared {
    let result = parse_resource(adapter, body)
      .network_adapter()
      .processors(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(calls.is_empty())
  let nic = parse_resource(adapter, {
    "Processors": link(page),
    "Controllers": controllers,
  }).network_adapter()
  let result = nic.processors(client)
  guard result.items is Value([z, a]) else { fail("expected two processors") }
  assert_eq([z.resource.uri, a.resource.uri], [page + "/Z", page + "/A"])
  assert_true(
    result.failures.length() == 1 &&
    result.failures.get(page + "/M") is Some(HttpStatus(404)),
  )
  assert_eq(calls, [page, next, page + "/Z", page + "/M", page + "/A"])
}

///|
async test "strict processor navigation stops at the unreadable advertised CPU" {
  let node = "/redfish/v1/Systems/node-4"
  let page = node + "/Processors"
  let requests = []
  let client = system_compute_fixture(requests, missing=page + "/5")
  guard client.systems() is [system] else {
    fail("expected one advertised system")
  }
  assert_eq(requests, ["/redfish/v1/", "/redfish/v1/Systems", node])
  requests.clear()
  try client.processors(system) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict processor reader to stop")
  }
  assert_eq(requests, [page, page + "?$skip=2", page + "/7", page + "/5"])
}

///|
async test "strict inventory returns all advertised processors and DIMMs on success" {
  let client = system_compute_fixture([])
  guard client.systems() is [system] else { fail("expected one system") }
  guard client.processors(system) is Value(processors) else {
    fail("expected processors")
  }
  assert_eq(processors.map(p => p.resource.id), [
    Some("7"),
    Some("5"),
    Some("2"),
    Some("gpu"),
  ])
  guard client.memory(system) is Value(modules) else { fail("expected DIMMs") }
  assert_eq(modules.map(m => m.device_locator.value()), [
    Some("DIMM B1"),
    Some("DIMM A1"),
  ])
}

///|
async test "one advertised system retains its readable CPUs and DIMMs independently" {
  let node = "/redfish/v1/Systems/node-4"
  let processors = node + "/Processors"
  let memory = node + "/Memory"
  for missing in [None, Some(processors + "/5"), Some(memory + "/B")] {
    let requests = []
    let client = system_compute_fixture(requests, missing?)
    guard client.systems() is [resource] else { fail("expected one system") }
    let system = resource.system_info()
    assert_eq(resource.uri, node)
    assert_eq(requests, ["/redfish/v1/", "/redfish/v1/Systems", node])
    requests.clear()
    let result = system.processors(client)
    guard result.items is Value(items) else {
      fail("expected readable processors")
    }
    let cpu_readings = items
      .filter(p => p.processor_type is Value("CPU"))
      .map(p => (p.model.value(), p.total_cores.value()))
    let first = (Some("Demo 24"), Some(24))
    let middle = (Some("Demo 16"), Some(16))
    let last = (Some("Demo 8"), Some(8))
    if missing == Some(processors + "/5") {
      assert_eq(cpu_readings, [first, last])
      assert_eq(result.failures.length(), 1)
      assert_true(
        result.failures.get(processors + "/5") is Some(HttpStatus(404)),
      )
    } else {
      assert_eq(cpu_readings, [first, middle, last])
      assert_true(result.failures.is_empty())
    }
    assert_true(items.last() is Some({ processor_type: Value("GPU"), .. }))
    assert_eq(requests, [
      processors,
      processors + "?$skip=2",
      processors + "/7",
      processors + "/5",
      processors + "/2",
      processors + "/gpu",
    ])
    requests.clear()
    let dimms = system.memory(client)
    guard dimms.items is Value(modules) else { fail("expected readable DIMMs") }
    let slots = modules.map(m => {
      (m.device_locator.value(), m.capacity_mib.value())
    })
    let slot_a = (Some("DIMM A1"), Some(16384.0))
    if missing == Some(memory + "/B") {
      assert_eq(slots, [slot_a])
      assert_eq(dimms.failures.length(), 1)
      assert_true(dimms.failures.get(memory + "/B") is Some(HttpStatus(404)))
    } else {
      assert_eq(slots, [(Some("DIMM B1"), Some(32768.0)), slot_a])
      assert_true(dimms.failures.is_empty())
    }
    assert_eq(requests, [memory, memory + "/B", memory + "/A"])
  }
}

///|
async test "absent processor link and empty processor collection fetch only declared resources" {
  let node = "/redfish/v1/Systems/node-4"
  let page = node + "/Processors"
  let requests = []
  let client = drive_volume_fixture(
    Map([(page, (200, "{\"Members\":[]}"))]),
    requests,
  )
  let no_link = parse_resource(node, {
    "Memory": { "@odata.id": "/redfish/v1/Systems/node-4/Memory" },
  })
  let absent = no_link.system_info().processors(client)
  assert_true(absent.items is Null)
  assert_true(absent.failures.is_empty())
  assert_true(client.processors(no_link) is Missing)
  assert_true(requests.is_empty())
  let empty = parse_resource(node, {
      "Processors": { "@odata.id": @json.to_json(page) },
    })
    .system_info()
    .processors(client)
  assert_true(empty.items is Null)
  assert_true(empty.failures.is_empty())
  assert_eq(requests, [page])
}

///|
async test "compute service locations stay independent of socket and DIMM topology" {
  let requests = []
  let client = system_compute_fixture(requests)
  guard client.systems() is [resource] else { fail("expected the system") }
  let system = resource.system_info()
  let processors = system.processors(client)
  let memory = system.memory(client)
  guard processors.items is Value([cpu, missing_cpu, _, _]) &&
    memory.items is Value([dimm, missing_dimm]) else {
    fail("expected saved compute inventory")
  }
  requests.clear()
  guard cpu.location() is Value(p) && dimm.location() is Value(m) else {
    fail("expected each component's own location")
  }
  assert_true(
    cpu.socket is Value("Socket 7") &&
    p.service_label is Value(" CPU bay 7 ") &&
    p.part_location_context is Value("Rear board"),
  )
  assert_true(
    dimm.device_locator is Value("DIMM B1") &&
    m.service_label is Value("B blue") &&
    m.part_location_context is Value("Front riser"),
  )
  assert_true(
    missing_cpu.socket is Value("Socket 5") && missing_cpu.location() is Missing,
  )
  assert_true(
    missing_dimm.device_locator is Value("DIMM A1") &&
    missing_dimm.location() is Missing,
  )
  assert_true(requests.is_empty())
}

///|
test "compute location preserves null objects and reported empty fields" {
  let path = "/redfish/v1/Systems/node-4"
  let unset = parse_resource(path, { "Location": null })
  assert_true(
    unset.memory().location() is Null && unset.processor().location() is Null,
  )
  let empty = parse_resource(path, { "Location": {} })
  for value in [empty.memory().location(), empty.processor().location()] {
    guard value is Value(location) else { fail("expected a declared location") }
    assert_true(
      location.service_label is Missing &&
      location.part_location_context is Missing,
    )
  }
  let partial = parse_resource(path, {
    "Location": {
      "PartLocation": { "ServiceLabel": "" },
      "PartLocationContext": null,
    },
  })
  for value in [partial.memory().location(), partial.processor().location()] {
    guard value is Value(location) else { fail("expected a partial location") }
    assert_true(
      location.service_label is Value("") &&
      location.part_location_context is Null,
    )
  }
}
