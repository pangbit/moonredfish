///|
async test "cooling unit component collections remain distinct and use only declared navigation" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
  let filters = owner + "/Strainers"
  let filter_first = filters + "/B"
  let filter_last = filters + "/A"
  let missing_filter = filters + "/unavailable"
  let next = filters + "?$skiptoken=second"
  let pumps = owner + "/PumpRack"
  let pump_path = pumps + "/B"
  let primary = owner + "/Supply"
  let port1 = primary + "/0"
  let secondary = owner + "/Return"
  let port2 = secondary + "/0"
  let sensor = owner + "/Sensors/Speed"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Filters": link(filters),
          "Pumps": link(pumps),
          "PrimaryCoolantConnectors": link(primary),
          "SecondaryCoolantConnectors": link(secondary),
          "Reservoirs": link(owner + "/Reservoir"),
          "EnvironmentMetrics": link(owner + "/EnvironmentMetrics"),
          "Actions": {
            "#CoolingUnit.SetMode": { "target": "/redfish/v1/Actions/ignored" },
          },
        },
      ),
      (
        filters,
        {
          "Members": [link(filter_first), link(missing_filter)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(filter_last)] }),
      (
        filter_first,
        { "Id": "B", "PhysicalContext": "LiquidOutlet", "RatedServiceHours": 4000 },
      ),
      (filter_last, { "Id": "A", "RatedServiceHours": null }),
      (pumps, { "Members": [link(pump_path)] }),
      (
        pump_path,
        {
          "Id": "B",
          "PumpSpeedPercent": {
            "Reading": 35,
            "DataSourceUri": Json::string(sensor),
          },
        },
      ),
      (primary, { "Members": [link(port1)] }),
      (port1, { "Id": "0", "FlowLitersPerMinute": { "Reading": 7.25 } }),
      (secondary, { "Members": [link(port2)] }),
      (port2, { "Id": "0", "FlowLitersPerMinute": { "Reading": 0 } }),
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
  let unit = client.get_cooling_unit(owner)
  assert_eq(reads, [owner])
  let f = unit.filters(client)
  guard f.items is Value([b, a]) else { fail("expected paginated filters") }
  assert_eq([b.resource.uri, a.resource.uri], [filter_first, filter_last])
  assert_eq(b.rated_service_hours.value(), Some(4000.0))
  assert_true(a.rated_service_hours is Null)
  assert_eq(f.failures.length(), 1)
  assert_true(f.failures.get(missing_filter) is Some(HttpStatus(404)))
  assert_eq(reads, [
    owner, filters, next, filter_first, missing_filter, filter_last,
  ])
  guard unit.pumps(client).items is Value([p]) &&
    p.speed_percent is Value(speed) else {
    fail("expected pump and reported speed")
  }
  assert_eq(p.resource.uri, pump_path)
  assert_eq(speed.reading.value(), Some(35.0))
  assert_eq(speed.data_source_uri().value(), Some(sensor))
  guard unit.primary_coolant_connectors(client).items is Value([supply]) &&
    unit.secondary_coolant_connectors(client).items is Value([return_port]) &&
    supply.flow_liters_per_minute is Value(supply_flow) &&
    return_port.flow_liters_per_minute is Value(return_flow) else {
    fail("expected independent connectors")
  }
  assert_eq([supply.resource.uri, return_port.resource.uri], [port1, port2])
  assert_eq([supply.resource.id, return_port.resource.id], [
    Some("0"),
    Some("0"),
  ])
  assert_eq([supply_flow.reading.value(), return_flow.reading.value()], [
    Some(7.25),
    Some(0.0),
  ])
  assert_eq(reads, [
    owner, filters, next, filter_first, missing_filter, filter_last, pumps, pump_path,
    primary, port1, secondary, port2,
  ])
}

///|
async test "an absent unit component never uses paths inferred from its owner or opposite side" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let returned = owner + "/Return"
  let snapshot = Client::from_inventory(Map([(returned, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let unit = parse_resource(owner, {
    "Pumps": null,
    "SecondaryCoolantConnectors": { "@odata.id": Json::string(returned) },
  }).cooling_unit()
  let f = unit.filters(client)
  let p = unit.pumps(client)
  let primary = unit.primary_coolant_connectors(client)
  assert_true(f.items is Null && f.failures.is_empty())
  assert_true(p.items is Null && p.failures.is_empty())
  assert_true(primary.items is Null && primary.failures.is_empty())
  assert_eq(reads, [])
  let s = unit.secondary_coolant_connectors(client)
  assert_true(s.items is Null && s.failures.is_empty())
  assert_eq(reads, [returned])
}
