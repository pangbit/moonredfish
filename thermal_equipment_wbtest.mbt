///|
async test "service thermal equipment preserves declared cooling loop groups without member reads" {
  let root = "/redfish/v1/"
  let equipment = root + "ThermalEquipment/plant"
  let loops = equipment + "/CoolingLoops"
  let missing = loops + "/unreported"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "ThermalEquipment": link(equipment) }),
      (
        equipment,
        {
          "Id": "plant",
          "Status": { "Health": "OK", "HealthRollup": "Warning" },
          "CoolingLoops": link(loops),
          "CoolingLoopRedundancy": [
            {
              "GroupName": "Liquid Loop A",
              "Status": { "Health": "Warning" },
              "RedundancyGroup": [
                link(loops + "/B"),
                link(missing),
                link(loops + "/A"),
              ],
            },
            { "GroupName": "Not yet reported", "RedundancyGroup": null },
          ],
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
  guard client.thermal_equipment(client.service_root()) is Value(summary) &&
    summary.status is Value(health) &&
    summary.cooling_loop_redundancy is Value([group, next]) &&
    group.status is Value(group_health) else {
    fail("expected reported thermal equipment and its groups")
  }
  assert_eq(summary.resource.uri, equipment)
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(health.health_rollup.value(), Some("Warning"))
  assert_eq(group_health.health.value(), Some("Warning"))
  assert_eq(group.group_name.value(), Some("Liquid Loop A"))
  assert_eq(
    group.member_links.value(),
    Some([loops + "/B", missing, loops + "/A"]),
  )
  assert_true(next.member_links is Null && next.status is Missing)
  assert_eq(client.get_thermal_equipment(equipment).resource.uri, equipment)
  assert_eq(reads, [root, equipment, equipment])
}

///|
async test "thermal equipment discovery distinguishes absent null and once-only expanded status" {
  let root = "/redfish/v1/"
  let equipment = root + "ThermalEquipment/plant"
  let client = Client::from_inventory(Map([]))
  assert_true(client.thermal_equipment(parse_resource(root, {})) is Missing)
  assert_true(
    client.thermal_equipment(parse_resource(root, { "ThermalEquipment": null }))
    is Null,
  )
  let expanded = parse_resource(root, {
    "ThermalEquipment": {
      "@odata.id": Json::string(equipment),
      "Id": "plant",
      "CoolingLoopRedundancy": [],
      "Status": null,
    },
  })
  guard client.thermal_equipment(expanded) is Value(summary) else {
    fail("expected one expanded thermal equipment read")
  }
  assert_true(
    summary.cooling_loop_redundancy is Value([]) && summary.status is Null,
  )
  try client.thermal_equipment(expanded) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the subsequent linked resource read")
  }
}

///|
test "thermal equipment refuses malformed declarations without inferring redundancy" {
  let path = "/redfish/v1/ThermalEquipment"
  for
    body in [
      ({ "CoolingLoopRedundancy": {} } : Json),
      { "CoolingLoopRedundancy": [{ "RedundancyGroup": [{}] }] },
      { "Status": { "HealthRollup": false } },
    ] {
    try parse_resource(path, body).thermal_equipment() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed summary")
    }
  }
}
