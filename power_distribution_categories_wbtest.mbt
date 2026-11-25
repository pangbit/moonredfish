///|
async test "facility distribution categories retain independent declared identity and ratings" {
  let equipment = "/redfish/v1/PowerEquipment/site"
  let shelves = equipment + "/Shelves"
  let next = shelves + "?$skiptoken=second"
  let buses = equipment + "/Buses"
  let gears = equipment + "/Switches"
  let transfers = equipment + "/Transfer"
  let first = shelves + "/B"
  let missing = shelves + "/unavailable"
  let last = shelves + "/A"
  let bus = buses + "/B"
  let gear = gears + "/B"
  let transfer = transfers + "/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        equipment,
        {
          "PowerShelves": link(shelves),
          "ElectricalBuses": link(buses),
          "Switchgear": link(gears),
          "TransferSwitches": link(transfers),
          "RackPDUs": link(equipment + "/Rack"),
        },
      ),
      (
        shelves,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (buses, { "Members": [link(bus)] }),
      (gears, { "Members": [link(gear)] }),
      (transfers, { "Members": [link(transfer)] }),
      (
        first,
        { "Id": "B", "EquipmentType": "PowerShelf", "PowerCapacityVA": 12000 },
      ),
      (last, { "Id": "A", "PowerCapacityVA": null }),
      (bus, { "Id": "B", "EquipmentType": "Bus", "PowerCapacityVA": 0 }),
      (gear, { "Id": "B", "EquipmentType": "Switchgear" }),
      (
        transfer,
        {
          "Id": "B",
          "EquipmentType": "AutomaticTransferSwitch",
          "Mains": link(transfer + "/Mains"),
          "Actions": {
            "#PowerDistribution.TransferControl": {
              "target": "/redfish/v1/PowerEquipment/Actions/ignored",
            },
          },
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
  let owner = client.get_power_equipment(equipment)
  assert_eq(reads, [equipment])
  let inventory = owner.power_shelves(client)
  guard inventory.items is Value([a, b]) else {
    fail("expected two readable power shelves")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.equipment_type.value(), Some("PowerShelf"))
  assert_eq(a.power_capacity_va.value(), Some(12000UL))
  assert_true(b.equipment_type is Missing && b.power_capacity_va is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [equipment, shelves, next, first, missing, last])
  guard owner.electrical_buses(client).items is Value([e]) &&
    owner.switchgear(client).items is Value([g]) &&
    owner.transfer_switches(client).items is Value([t]) else {
    fail("expected the three independently declared categories")
  }
  assert_eq([e.resource.uri, g.resource.uri, t.resource.uri], [
    bus, gear, transfer,
  ])
  assert_eq(
    [
      e.equipment_type.value(),
      g.equipment_type.value(),
      t.equipment_type.value(),
    ],
    [Some("Bus"), Some("Switchgear"), Some("AutomaticTransferSwitch")],
  )
  assert_eq(e.power_capacity_va.value(), Some(0UL))
  assert_eq([e.resource.id, g.resource.id, t.resource.id], [
    Some("B"),
    Some("B"),
    Some("B"),
  ])
  assert_eq(reads, [
    equipment, shelves, next, first, missing, last, buses, bus, gears, gear, transfers,
    transfer,
  ])
}

///|
async test "a null or missing facility distribution declaration is not substituted from another category" {
  let equipment = "/redfish/v1/PowerEquipment/site"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let owner = parse_resource(equipment, {
    "TransferSwitches": null,
    "PowerShelves": null,
  }).power_equipment()
  for
    result in [
      owner.power_shelves(client),
      owner.electrical_buses(client),
      owner.switchgear(client),
      owner.transfer_switches(client),
    ] {
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}
