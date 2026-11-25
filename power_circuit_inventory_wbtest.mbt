///|
async test "mains and branches are independent and ratings are not measured values" {
  let unit = "/redfish/v1/PowerEquipment/site/Rack/B"
  let mains = unit + "/Inputs"
  let branches = unit + "/BranchOutputs"
  let next = mains + "?$skiptoken=second"
  let first = mains + "/B"
  let missing = mains + "/unavailable"
  let last = mains + "/A"
  let branch = branches + "/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        unit,
        {
          "Mains": link(mains),
          "Branches": link(branches),
          "Feeders": link(unit + "/Feeders"),
          "Subfeeds": link(unit + "/Subfeeds"),
        },
      ),
      (
        mains,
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
          "CircuitType": "Mains",
          "NominalVoltage": "AC200To240V",
          "NominalFrequencyHz": 50,
          "RatedCurrentAmps": 16.25,
          "Status": { "Health": "Warning" },
          "Voltage": {
            "Reading": 209,
            "DataSourceUri": "/redfish/v1/PowerEquipment/Sensors/ignored",
          },
          "CurrentAmps": { "Reading": 3.25 },
          "FrequencyHz": { "Reading": 49.8 },
          "Actions": {
            "#Circuit.BreakerControl": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
          },
        },
      ),
      (last, { "Id": "A", "RatedCurrentAmps": null }),
      (branches, { "Members": [link(branch)] }),
      (
        branch,
        {
          "Id": "B",
          "CircuitType": "Branch",
          "NominalVoltage": "AC230V",
          "RatedCurrentAmps": 0,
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
  let pdu = client.get_power_distribution(unit)
  assert_eq(reads, [unit])
  let input = pdu.mains(client)
  guard input.items is Value([a, b]) && a.status is Value(health) else {
    fail("expected two mains circuits with reported metadata")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.circuit_type.value(), Some("Mains"))
  assert_eq(a.nominal_voltage.value(), Some("AC200To240V"))
  assert_eq([a.nominal_frequency_hz.value(), a.rated_current_amps.value()], [
    Some(50.0),
    Some(16.25),
  ])
  assert_eq(health.health.value(), Some("Warning"))
  assert_true(b.circuit_type is Missing && b.rated_current_amps is Null)
  assert_eq(input.failures.length(), 1)
  assert_true(input.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [unit, mains, next, first, missing, last])
  guard pdu.branches(client).items is Value([out]) else {
    fail("expected the independently declared branch circuit")
  }
  assert_eq(out.resource.uri, branch)
  assert_eq(out.resource.id, a.resource.id)
  assert_eq(out.circuit_type.value(), Some("Branch"))
  assert_eq(out.nominal_voltage.value(), Some("AC230V"))
  assert_eq(out.rated_current_amps.value(), Some(0.0))
  assert_eq(reads, [unit, mains, next, first, missing, last, branches, branch])
  assert_eq(client.get_circuit(branch).resource.uri, branch)
}

///|
async test "missing mains and null branch declarations do not infer circuits" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let unit = parse_resource(path, { "Branches": null }).power_distribution()
  for result in [unit.mains(client), unit.branches(client)] {
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "circuit values do not coerce nominal voltage or substitute measurements" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Inputs/B"
  let sample = parse_resource(path, {
    "Voltage": { "Reading": 230 },
    "FrequencyHz": { "Reading": 50 },
    "CurrentAmps": { "Reading": 8 },
  }).circuit()
  assert_true(
    sample.nominal_voltage is Missing &&
    sample.nominal_frequency_hz is Missing &&
    sample.rated_current_amps is Missing,
  )
  for body in [({ "NominalVoltage": 230 } : Json), { "RatedCurrentAmps": "8" }] {
    try parse_resource(path, body).circuit() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid reported metadata")
    }
  }
}
