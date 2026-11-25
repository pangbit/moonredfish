///|
async test "battery protected component declarations are local and navigation is explicit" {
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B"
  let memory = "/redfish/v1/Systems/node/Memory/"
  let controllers = "/redfish/v1/Systems/node/Storage/raid/Controllers/"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let unreachable_memory = memory + "unavailable"
  let unreachable_controller = controllers + "unavailable"
  let snapshot = Client::from_inventory(
    Map([
      (
        battery,
        {
          "Links": {
            "Memory": [
              link(memory + "B"),
              link(unreachable_memory),
              link(memory + "A"),
            ],
            "StorageControllers": [
              link(controllers + "A"),
              link(unreachable_controller),
            ],
          },
        },
      ),
      (memory + "B", { "DeviceLocator": "B1" }),
      (memory + "A", { "DeviceLocator": "A1" }),
      (controllers + "A", { "Model": "Demo RAID controller" }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let backup = client.get_battery(battery)
  assert_eq(
    backup.protected_memory_links().value(),
    Some([memory + "B", unreachable_memory, memory + "A"]),
  )
  assert_eq(
    backup.protected_storage_controller_links().value(),
    Some([controllers + "A", unreachable_controller]),
  )
  assert_eq(reads, [battery])
  let modules = backup.protected_memory(client)
  let protected_controllers = backup.protected_storage_controllers(client)
  guard modules.items is Value([b, a]) &&
    protected_controllers.items is Value([controller]) else {
    fail("expected the readable protected resources")
  }
  assert_eq([b.resource.uri, a.resource.uri], [memory + "B", memory + "A"])
  assert_eq(b.device_locator.value(), Some("B1"))
  assert_eq(a.device_locator.value(), Some("A1"))
  assert_eq(controller.resource.uri, controllers + "A")
  assert_eq(controller.model.value(), Some("Demo RAID controller"))
  assert_eq(modules.failures.length(), 1)
  assert_eq(protected_controllers.failures.length(), 1)
  assert_true(modules.failures.get(unreachable_memory) is Some(HttpStatus(404)))
  assert_true(
    protected_controllers.failures.get(unreachable_controller)
    is Some(HttpStatus(404)),
  )
  assert_eq(reads, [
    battery,
    memory + "B",
    unreachable_memory,
    memory + "A",
    controllers + "A",
    unreachable_controller,
  ])
}

///|
async test "battery protection arrays preserve unknown or intentionally empty declarations" {
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B"
  let missing = parse_resource(battery, {}).battery()
  let null_links = parse_resource(battery, { "Links": null }).battery()
  let reported = parse_resource(battery, {
    "Links": { "Memory": [], "StorageControllers": null },
  }).battery()
  assert_true(missing.protected_memory_links() is Missing)
  assert_true(missing.protected_storage_controller_links() is Missing)
  assert_true(null_links.protected_memory_links() is Null)
  assert_true(null_links.protected_storage_controller_links() is Null)
  assert_true(reported.protected_memory_links() is Value([]))
  assert_true(reported.protected_storage_controller_links() is Null)
  let client = Client::from_inventory(Map([]))
  for unit in [missing, null_links, reported] {
    let memory = unit.protected_memory(client)
    let controllers = unit.protected_storage_controllers(client)
    assert_true(memory.items is Null && memory.failures.is_empty())
    assert_true(controllers.items is Null && controllers.failures.is_empty())
  }
}

///|
test "battery protection rejects malformed links rather than inferring a chassis-wide dependency" {
  let battery = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B"
  let unit = parse_resource(battery, {
    "Links": { "Memory": [{ "Id": "dimm0" }], "StorageControllers": [] },
  }).battery()
  assert_true(unit.protected_storage_controller_links() is Value([]))
  try unit.protected_memory_links() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a malformed component declaration")
  }
}
