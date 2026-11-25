///|
async test "cooling loop connector sides stay independent across pages and unavailable members" {
  let path = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
  let primary = path + "/SupplyPorts"
  let next = primary + "?$skiptoken=second"
  let secondary = path + "/ReturnPorts"
  let same_id_primary = primary + "/0"
  let same_id_secondary = secondary + "/0"
  let other = primary + "/1"
  let absent = primary + "/unavailable"
  let source = path + "/Sensors/flow"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        path,
        {
          "PrimaryCoolantConnectors": link(primary),
          "SecondaryCoolantConnectors": link(secondary),
          "CoolingManagerURI": "https://cooling-manager.example.invalid",
          "Links": { "ManagedBy": [link(path + "/manager")] },
        },
      ),
      (
        primary,
        {
          "Members": [link(same_id_primary), link(absent)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(other)] }),
      (secondary, { "Members": [link(same_id_secondary)] }),
      (
        same_id_primary,
        {
          "Id": "0",
          "FlowLitersPerMinute": {
            "Reading": 7.25,
            "DataSourceUri": Json::string(source),
          },
          "HeatRemovedkW": { "Reading": 1.5 },
          "Status": { "Health": "OK" },
        },
      ),
      (other, { "Id": "1", "FlowLitersPerMinute": null }),
      (
        same_id_secondary,
        {
          "Id": "0",
          "FlowLitersPerMinute": { "Reading": 0 },
          "HeatRemovedkW": null,
          "Status": { "Health": "Warning" },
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
  let cooling = client.get_cooling_loop(path)
  assert_eq(reads, [path])
  let p = cooling.primary_coolant_connectors(client)
  guard p.items is Value([a, b]) && a.flow_liters_per_minute is Value(flow) else {
    fail("expected two readable primary connectors with the measured flow")
  }
  assert_eq([a.resource.uri, b.resource.uri], [same_id_primary, other])
  assert_eq(flow.reading.value(), Some(7.25))
  assert_eq(flow.data_source_uri().value(), Some(source))
  assert_true(b.flow_liters_per_minute is Null)
  assert_eq(p.failures.length(), 1)
  assert_true(p.failures.get(absent) is Some(HttpStatus(404)))
  assert_eq(reads, [path, primary, next, same_id_primary, absent, other])
  let s = cooling.secondary_coolant_connectors(client)
  guard s.items is Value([c]) && c.flow_liters_per_minute is Value(return_flow) else {
    fail("expected the separate secondary connector")
  }
  assert_eq(c.resource.uri, same_id_secondary)
  assert_eq([a.resource.id, c.resource.id], [Some("0"), Some("0")])
  assert_eq(return_flow.reading.value(), Some(0.0))
  assert_true(c.heat_removed_kw is Null && s.failures.is_empty())
  assert_eq(reads, [
    path, primary, next, same_id_primary, absent, other, secondary, same_id_secondary,
  ])
  guard client.secondary_coolant_connectors(cooling.resource) is Value([strict]) else {
    fail("expected strict read of the secondary side")
  }
  assert_eq(strict.resource.uri, same_id_secondary)
  try client.primary_coolant_connectors(cooling.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict primary collection to report its own failure")
  }
}

///|
async test "cooling loop connectors do not fall back across sides or collapse strict link states" {
  let path = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/A"
  let empty = path + "/ReturnPorts"
  let snapshot = Client::from_inventory(Map([(empty, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let cooling = parse_resource(path, {
    "PrimaryCoolantConnectors": null,
    "SecondaryCoolantConnectors": { "@odata.id": Json::string(empty) },
  }).cooling_loop()
  assert_true(client.primary_coolant_connectors(cooling.resource) is Null)
  assert_true(client.secondary_coolant_connectors(parse_resource(path, {})) is Missing)
  let p = cooling.primary_coolant_connectors(client)
  assert_true(p.items is Null && p.failures.is_empty())
  assert_eq(reads, [])
  assert_true(client.secondary_coolant_connectors(cooling.resource) is Value([]))
  let s = cooling.secondary_coolant_connectors(client)
  assert_true(s.items is Null && s.failures.is_empty())
  assert_eq(reads, [empty, empty])
}
