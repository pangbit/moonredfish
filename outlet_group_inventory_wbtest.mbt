///|
async test "outlet groups retain declared outlet and nested-group URIs without navigating them" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/B"
  let groups = owner + "/OutletGroups"
  let next = groups + "?$skiptoken=second"
  let first = groups + "/B"
  let missing = groups + "/unavailable"
  let last = groups + "/A"
  let outlet_a = owner + "/Receptacles/A"
  let outlet_b = owner + "/Receptacles/B"
  let subgroup = groups + "/outside"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "OutletGroups": link(groups),
          "Outlets": link(owner + "/Receptacles"),
        },
      ),
      (
        groups,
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
          "OutletGroupType": "HardwareDefined",
          "Status": { "Health": "Warning" },
          "Links": {
            "Outlets": [link(outlet_b), link(outlet_a)],
            "OutletGroups": [link(subgroup)],
          },
          "Actions": {
            "#OutletGroup.PowerControl": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
          },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "OutletGroupType": "UserDefined",
          "Links": { "Outlets": [], "OutletGroups": null },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let unit = client.get_power_distribution(owner)
  assert_eq(reads, [owner])
  let inventory = unit.outlet_groups(client)
  guard inventory.items is Value([a, b]) && a.status is Value(health) else {
    fail("expected groups in advertised service order")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq([a.group_type.value(), b.group_type.value()], [
    Some("HardwareDefined"),
    Some("UserDefined"),
  ])
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(a.outlet_links.value(), Some([outlet_b, outlet_a]))
  assert_eq(a.group_links.value(), Some([subgroup]))
  assert_true(b.outlet_links is Value([]) && b.group_links is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, groups, next, first, missing, last])
  assert_eq(client.get_outlet_group(last).resource.uri, last)
}

///|
async test "missing group link never falls back to physical outlets" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let unit = parse_resource(owner, {
    "Outlets": { "@odata.id": Json::string(owner + "/Receptacles") },
  }).power_distribution()
  let inventory = unit.outlet_groups(client)
  assert_true(inventory.items is Null && inventory.failures.is_empty())
  let group = parse_resource(owner, {}).outlet_group()
  assert_true(group.outlet_links is Missing && group.group_links is Missing)
  assert_eq(reads, [])
}
