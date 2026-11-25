///|
async test "outlet inventory follows only its distribution unit's declared outlet collection" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/B"
  let outlets = owner + "/Receptacles"
  let next = outlets + "?$skiptoken=second"
  let first = outlets + "/B"
  let missing = outlets + "/unavailable"
  let last = outlets + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Outlets": link(outlets),
          "OutletGroups": link(owner + "/OutletGroups"),
          "Branches": link(owner + "/Branches"),
        },
      ),
      (
        outlets,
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
          "OutletType": "IEC_60320_C13",
          "VoltageType": "AC",
          "NominalVoltage": "AC230V",
          "PhaseWiringType": "OnePhase3Wire",
          "RatedCurrentAmps": 9.5,
          "Status": { "Health": "Warning" },
          "CurrentAmps": {
            "Reading": 2.5,
            "DataSourceUri": "/redfish/v1/PowerEquipment/Sensors/ignored",
          },
          "Links": { "BranchCircuit": link(owner + "/Branches/A") },
          "Actions": {
            "#Outlet.PowerControl": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
          },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "OutletType": "VendorReceptacle",
          "RatedCurrentAmps": null,
          "Voltage": { "Reading": 230 },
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
  let pdu = client.get_power_distribution(owner)
  assert_eq(reads, [owner])
  let inventory = pdu.outlets(client)
  guard inventory.items is Value([b, a]) && b.status is Value(health) else {
    fail("expected separate outlet metadata in service order")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.outlet_type.value(), Some("IEC_60320_C13"))
  assert_eq(b.voltage_type.value(), Some("AC"))
  assert_eq(b.nominal_voltage.value(), Some("AC230V"))
  assert_eq(b.phase_wiring_type.value(), Some("OnePhase3Wire"))
  assert_eq(b.rated_current_amps.value(), Some(9.5))
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(a.outlet_type.value(), Some("VendorReceptacle"))
  assert_true(a.nominal_voltage is Missing && a.rated_current_amps is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, outlets, next, first, missing, last])
  assert_eq(client.get_outlet(last).resource.uri, last)
}

///|
async test "absent or null outlets do not inherit a group or circuit collection" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let missing = parse_resource(path, {
    "OutletGroups": { "@odata.id": Json::string(path + "/Groups") },
  }).power_distribution()
  let unreported = parse_resource(path, { "Outlets": null }).power_distribution()
  for item in [missing, unreported] {
    let result = item.outlets(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "outlet ratings preserve zero and never use observed current as a rating" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B"
  let outlet = parse_resource(path, { "RatedCurrentAmps": 0 }).outlet()
  assert_eq(outlet.rated_current_amps.value(), Some(0.0))
  let measured = parse_resource(path, { "CurrentAmps": { "Reading": 0 } }).outlet()
  assert_true(measured.rated_current_amps is Missing)
  try parse_resource(path, { "NominalVoltage": 230 }).outlet() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected the reported voltage class string")
  }
}
