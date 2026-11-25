///|
async test "power-domain distribution roles retain independent URIs and no nested reads" {
  let domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
  let bus = "/redfish/v1/PowerEquipment/Buses/0"
  let missing = "/redfish/v1/PowerEquipment/Buses/unavailable"
  let another = "/redfish/v1/PowerEquipment/Buses/1"
  let shelf = "/redfish/v1/PowerEquipment/Shelves/0"
  let switchgear = "/redfish/v1/PowerEquipment/Switchgear/0"
  let transfer = "/redfish/v1/PowerEquipment/Transfer/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        domain,
        {
          "Links": {
            "ElectricalBuses": [link(bus), link(missing), link(another)],
            "PowerShelves": [link(shelf)],
            "Switchgear": [link(switchgear)],
            "TransferSwitches": [link(transfer)],
            "ManagedBy": [link("/redfish/v1/Managers/ignored")],
          },
        },
      ),
      (bus, { "Id": "0", "EquipmentType": "Bus", "PowerCapacityVA": 0 }),
      (another, { "Id": "1" }),
      (
        shelf,
        { "Id": "0", "EquipmentType": "PowerShelf", "PowerCapacityVA": null },
      ),
      (
        switchgear,
        {
          "Id": "0",
          "Status": { "Health": "Warning" },
          "Mains": link(switchgear + "/Inputs"),
        },
      ),
      (transfer, { "Id": "0", "EquipmentType": "ManualTransferSwitch" }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get_power_domain(domain)
  assert_eq(owner.electrical_bus_uris().value(), Some([bus, missing, another]))
  assert_eq(owner.power_shelf_uris().value(), Some([shelf]))
  assert_eq(owner.switchgear_uris().value(), Some([switchgear]))
  assert_eq(owner.transfer_switch_uris().value(), Some([transfer]))
  assert_eq(reads, [domain])
  let buses = owner.electrical_buses(client)
  guard buses.items is Value([bus_observed, extra]) else {
    fail("expected ordered readable electrical buses")
  }
  assert_eq([bus_observed.resource.uri, extra.resource.uri], [bus, another])
  assert_eq(bus_observed.power_capacity_va.value(), Some(0UL))
  assert_eq(buses.failures.length(), 1)
  assert_true(buses.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [domain, bus, missing, another])
  guard owner.power_shelves(client).items is Value([s]) else {
    fail("expected shelf")
  }
  assert_eq(s.resource.uri, shelf)
  assert_true(s.power_capacity_va is Null)
  guard owner.switchgear(client).items is Value([g]) else {
    fail("expected switchgear")
  }
  assert_eq(g.resource.uri, switchgear)
  assert_true(g.equipment_type is Missing)
  assert_eq(g.status.value().unwrap().health.value(), Some("Warning"))
  guard owner.transfer_switches(client).items is Value([t]) else {
    fail("expected transfer switch")
  }
  assert_eq(t.resource.uri, transfer)
  assert_eq(t.equipment_type.value(), Some("ManualTransferSwitch"))
  assert_eq(t.resource.id, s.resource.id)
  assert_eq(reads, [domain, bus, missing, another, shelf, switchgear, transfer])
}

///|
async test "unknown membership does not query other declared domain roles" {
  let owner = parse_resource("/redfish/v1/Facilities/site/Power/Inventory/B", {
    "ElectricalBuses": [{ "@odata.id": "/redfish/v1/PowerEquipment/Buses/0" }],
    "Links": {
      "PowerShelves": null,
      "Switchgear": [],
      "RackPDUs": [{ "@odata.id": "/redfish/v1/PowerEquipment/RackPDUs/0" }],
    },
  }).power_domain()
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.electrical_bus_uris() is Missing)
  assert_true(owner.power_shelf_uris() is Null)
  assert_true(owner.switchgear_uris() is Value([]))
  assert_true(owner.transfer_switch_uris() is Missing)
  assert_true(owner.electrical_buses(client).items is Null)
  assert_true(owner.power_shelves(client).items is Null)
  assert_true(owner.switchgear(client).items is Null)
  assert_true(owner.transfer_switches(client).items is Null)
  assert_eq(reads, [])
}
