///|
async test "power subsystem summary reads budget and status without additional inventory or metrics requests" {
  let chassis = "/redfish/v1/Chassis/rack"
  let power = chassis + "/PowerSubsystem/current"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (chassis, { "PowerSubsystem": link(power) }),
      (
        power,
        {
          "CapacityWatts": 1500.5,
          "Allocation": { "AllocatedWatts": 1100.25, "RequestedWatts": 1300 },
          "Status": {
            "State": "Enabled",
            "Health": "OK",
            "HealthRollup": "Warning",
          },
          "PowerSupplies": link(power + "/PowerSupplies"),
          "Batteries": link(power + "/Batteries"),
        },
      ),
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
  guard client.power_subsystem(client.get(chassis)) is Value(resource) else {
    fail("expected the chassis's advertised power subsystem")
  }
  let summary = resource.power_subsystem_summary()
  assert_eq(summary.resource.uri, power)
  assert_eq(summary.capacity_watts.value(), Some(1500.5))
  guard summary.allocation is Value(allocation) &&
    summary.status is Value(status) else {
    fail("expected the budget and status")
  }
  assert_eq(allocation.allocated_watts.value(), Some(1100.25))
  assert_eq(allocation.requested_watts.value(), Some(1300.0))
  assert_eq(status.state.value(), Some("Enabled"))
  assert_eq(status.health.value(), Some("OK"))
  assert_eq(status.health_rollup.value(), Some("Warning"))
  assert_eq(reads, [chassis, power])
}

///|
test "power subsystem summaries preserve missing, null and zero independently" {
  let path = "/redfish/v1/Chassis/rack/PowerSubsystem"
  let missing = parse_resource(path, {}).power_subsystem_summary()
  assert_true(missing.capacity_watts is Missing)
  assert_true(missing.allocation is Missing && missing.status is Missing)
  let nulls = parse_resource(path, {
    "CapacityWatts": 0,
    "Allocation": null,
    "Status": null,
  }).power_subsystem_summary()
  assert_eq(nulls.capacity_watts.value(), Some(0.0))
  assert_true(nulls.allocation is Null && nulls.status is Null)
  let partial = parse_resource(path, {
    "CapacityWatts": null,
    "Allocation": { "AllocatedWatts": 0 },
  }).power_subsystem_summary()
  assert_true(partial.capacity_watts is Null)
  guard partial.allocation is Value(allocation) else {
    fail("expected partial budget")
  }
  assert_eq(allocation.allocated_watts.value(), Some(0.0))
  assert_true(allocation.requested_watts is Missing)
}

///|
test "malformed subsystem budget is not coerced to zero or inferred from other fields" {
  let path = "/redfish/v1/Chassis/rack/PowerSubsystem"
  for
    body in [
      ({ "Allocation": [] } : Json),
      { "CapacityWatts": "1500" },
      { "Allocation": { "AllocatedWatts": "1100.25" } },
      { "Status": { "HealthRollup": 1 } },
    ] {
    try parse_resource(path, body).power_subsystem_summary() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed subsystem summary to fail")
    }
  }
}
