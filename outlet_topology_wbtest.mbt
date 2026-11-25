///|
async test "circuit and outlet declarations stay independent without recursive reads" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/B"
  let circuit = owner + "/BranchOutputs/B"
  let other_branch = owner + "/BranchOutputs/A"
  let first = owner + "/Receptacles/A"
  let missing = owner + "/Receptacles/unavailable"
  let external_group = owner + "/OutletGroups/demo"
  let distribution = owner + "/Inputs/demo"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        circuit,
        {
          "Id": "B",
          "CircuitType": "Branch",
          "Links": {
            "Outlets": [link(first), link(missing)],
            "OutletGroups": [link(external_group)],
          },
        },
      ),
      (
        first,
        {
          "Id": "A",
          "OutletType": "IEC_60320_C13",
          "Links": {
            "BranchCircuit": link(other_branch),
            "DistributionCircuits": [link(distribution)],
          },
        },
      ),
      (
        other_branch,
        {
          "Id": "A",
          "CircuitType": "Branch",
          "NominalVoltage": "AC230V",
          "Links": { "Outlets": [link(first)] },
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
  let input = client.get_circuit(circuit)
  assert_eq(input.outlet_links().value(), Some([first, missing]))
  assert_eq(reads, [circuit])
  let inventory = input.outlets(client)
  guard inventory.items is Value([outlet]) else {
    fail("expected readable outlet")
  }
  assert_eq(outlet.resource.uri, first)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(inventory.failures.length(), 1)
  assert_eq(outlet.branch_circuit_link().value(), Some(other_branch))
  assert_eq(reads, [circuit, first, missing])
  guard outlet.branch_circuit(client) is Value(branch) else {
    fail("expected the separately declared branch")
  }
  assert_eq(branch.resource.uri, other_branch)
  assert_eq(branch.nominal_voltage.value(), Some("AC230V"))
  assert_eq(reads, [circuit, first, missing, other_branch])
}

///|
async test "missing null and empty topology declarations do not substitute other links" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let absent = parse_resource(owner, { "Links": { "DistributionCircuits": [] } }).outlet()
  let explicit_null = parse_resource(owner, {
    "Links": { "BranchCircuit": null },
  }).outlet()
  assert_true(absent.branch_circuit(client) is Missing)
  assert_true(explicit_null.branch_circuit(client) is Null)
  let no_outlets = parse_resource(owner, { "Links": { "Outlets": [] } }).circuit()
  assert_true(no_outlets.outlet_links() is Value([]))
  let inventory = no_outlets.outlets(client)
  assert_true(inventory.items is Null && inventory.failures.is_empty())
  assert_eq(reads, [])
}
