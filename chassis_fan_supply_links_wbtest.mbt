///|
async test "chassis fans and supplying PSUs use only direct modern declarations" {
  let rack = "/redfish/v1/Chassis/rack"
  let fan = "/redfish/v1/Chassis/shared/Fans/0"
  let missing = "/redfish/v1/Chassis/shared/Fans/unavailable"
  let redundant = "/redfish/v1/Chassis/shared/Fans/1"
  let supply = "/redfish/v1/Chassis/shared/PowerSupplies/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        rack,
        {
          "Links": {
            "Fans": [link(fan), link(missing), link(redundant)],
            "PowerSupplies": [link(supply)],
          },
        },
      ),
      (
        fan,
        {
          "Id": "0",
          "SpeedPercent": { "Reading": 0 },
          "Assembly": link(fan + "/Assembly"),
        },
      ),
      (redundant, { "Id": "1", "SpeedPercent": { "Reading": null } }),
      (
        supply,
        {
          "Id": "0",
          "PowerCapacityWatts": 800,
          "Status": { "Health": "Warning" },
          "Metrics": link(supply + "/Metrics"),
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get(rack).chassis_info()
  assert_eq(owner.fan_uris().value(), Some([fan, missing, redundant]))
  assert_eq(owner.power_supply_uris().value(), Some([supply]))
  assert_eq(seen, [rack])
  let fans = owner.fans(client)
  guard fans.items is Value([a, b]) else {
    fail("expected ordered modern fans")
  }
  assert_eq([a.resource.unwrap().uri, b.resource.unwrap().uri], [fan, redundant])
  assert_eq(a.speed_percent.value().unwrap().reading.value(), Some(0.0))
  assert_true(b.speed_percent.value().unwrap().reading is Null)
  assert_eq(fans.failures.length(), 1)
  assert_true(fans.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [rack, fan, missing, redundant])
  let power = owner.power_supplies(client)
  guard power.items is Value([p]) else {
    fail("expected the separate supplying PSU")
  }
  assert_eq(p.resource.unwrap().uri, supply)
  assert_eq(p.id.value(), a.id.value())
  assert_eq(p.power_capacity_watts.value(), Some(800.0))
  assert_eq(p.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(power.failures.is_empty())
  assert_eq(seen, [rack, fan, missing, redundant, supply])
}

///|
async test "direct fan and supply absence never falls back to subsystems or parent" {
  let rack = "/redfish/v1/Chassis/rack"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let owner = parse_resource(rack, {
    "ThermalManagedByParent": true,
    "PoweredByParent": true,
    "Thermal": link(rack + "/Thermal"),
    "ThermalSubsystem": link(rack + "/ThermalSubsystem"),
    "Power": link(rack + "/Power"),
    "PowerSubsystem": link(rack + "/PowerSubsystem"),
    "Links": {
      "Contains": [],
      "ContainedBy": link("/redfish/v1/Chassis/parent"),
      "PowerSupplies": null,
    },
  }).chassis_info()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.fan_uris() is Missing)
  assert_true(owner.power_supply_uris() is Null)
  assert_true(owner.fans(client).items is Null)
  assert_true(owner.power_supplies(client).items is Null)
  assert_eq(seen, [])
}
