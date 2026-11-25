///|
async test "feeders and subfeeds inventory is independent even when local IDs match" {
  let owner = "/redfish/v1/PowerEquipment/site/Floor/B"
  let feeders = owner + "/FeederOutputs"
  let subfeeds = owner + "/AuxiliaryOutputs"
  let next = feeders + "?$skiptoken=second"
  let first = feeders + "/B"
  let unavailable = feeders + "/unavailable"
  let last = feeders + "/A"
  let aux = subfeeds + "/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Feeders": link(feeders),
          "Subfeeds": link(subfeeds),
          "Mains": link(owner + "/Inputs"),
          "Branches": link(owner + "/Branches"),
        },
      ),
      (
        feeders,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "CircuitType": "Feeder",
          "NominalVoltage": "AC400V",
          "RatedCurrentAmps": 63,
          "Status": { "Health": "OK" },
          "Actions": {
            "#Circuit.PowerControl": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
          },
          "CurrentAmps": {
            "Reading": 12.5,
            "DataSourceUri": "/redfish/v1/PowerEquipment/Sensors/ignored",
          },
        },
      ),
      (last, { "Id": "A", "RatedCurrentAmps": null }),
      (subfeeds, { "Members": [link(aux)] }),
      (
        aux,
        {
          "Id": "B",
          "CircuitType": "Subfeed",
          "NominalVoltage": "AC230V",
          "RatedCurrentAmps": 0,
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let unit = client.get_power_distribution(owner)
  assert_eq(reads, [owner])
  let inventory = unit.feeders(client)
  guard inventory.items is Value([a, b]) && a.status is Value(health) else {
    fail("expected readable feeders across two advertised pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.circuit_type.value(), Some("Feeder"))
  assert_eq(a.nominal_voltage.value(), Some("AC400V"))
  assert_eq(a.rated_current_amps.value(), Some(63.0))
  assert_eq(health.health.value(), Some("OK"))
  assert_true(b.circuit_type is Missing && b.rated_current_amps is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, feeders, next, first, unavailable, last])
  guard unit.subfeeds(client).items is Value([outlet]) else {
    fail("expected the explicitly linked subfeed")
  }
  assert_eq(outlet.resource.uri, aux)
  assert_eq(outlet.resource.id, a.resource.id)
  assert_eq(outlet.circuit_type.value(), Some("Subfeed"))
  assert_eq(outlet.rated_current_amps.value(), Some(0.0))
  assert_eq(reads, [
    owner, feeders, next, first, unavailable, last, subfeeds, aux,
  ])
}

///|
async test "no feeder or subfeed paths are guessed from other declared circuit families" {
  let owner = "/redfish/v1/PowerEquipment/site/Floor/A"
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
    "Feeders": null,
    "Mains": { "@odata.id": Json::string(owner + "/Inputs") },
  }).power_distribution()
  for inventory in [unit.feeders(client), unit.subfeeds(client)] {
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [])
}
