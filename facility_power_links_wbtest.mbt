///|
fn assert_single_facility_distribution(
  result : TypedCollection[PowerDistribution],
  uri : String,
  id : String,
) -> Unit raise {
  guard result.items is Value([item]) else {
    fail("expected one directly declared distribution unit")
  }
  assert_eq(item.resource.uri, uri)
  assert_eq(item.resource.id, Some(id))
  assert_true(result.failures.is_empty())
}

///|
async test "facility direct distribution roles do not read power domains or the global catalog" {
  let site = "/redfish/v1/Facilities/site"
  let root = "/redfish/v1/PowerEquipment"
  let rack = root + "/RackPDUs/0"
  let available = root + "/RackPDUs/1"
  let missing = root + "/RackPDUs/unavailable"
  let floor = root + "/FloorPDUs/0"
  let bus = root + "/ElectricalBuses/0"
  let shelf = root + "/PowerShelves/0"
  let switchgear = root + "/Switchgear/0"
  let transfer = root + "/TransferSwitches/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        site,
        {
          "PowerDomains": link(site + "/PowerDomains"),
          "Links": {
            "RackPDUs": [link(rack), link(missing), link(available)],
            "FloorPDUs": [link(floor)],
            "ElectricalBuses": [link(bus)],
            "PowerShelves": [link(shelf)],
            "Switchgear": [link(switchgear)],
            "TransferSwitches": [link(transfer)],
          },
        },
      ),
      (
        rack,
        {
          "Id": "0",
          "PowerCapacityVA": 6000,
          "Metrics": link(rack + "/Metrics"),
          "Outlets": link(rack + "/Outlets"),
        },
      ),
      (available, { "Id": "1" }),
      (floor, { "Id": "0", "EquipmentType": "FloorPDU" }),
      (bus, { "Id": "0", "EquipmentType": "Bus" }),
      (shelf, { "Id": "0", "EquipmentType": "PowerShelf" }),
      (switchgear, { "Id": "0", "EquipmentType": "Switchgear" }),
      (transfer, { "Id": "0", "EquipmentType": "AutomaticTransferSwitch" }),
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
  let owner = client.get_facility(site)
  assert_eq(owner.rack_pdu_uris().value(), Some([rack, missing, available]))
  assert_eq(owner.floor_pdu_uris().value(), Some([floor]))
  assert_eq(owner.electrical_bus_uris().value(), Some([bus]))
  assert_eq(owner.power_shelf_uris().value(), Some([shelf]))
  assert_eq(owner.switchgear_uris().value(), Some([switchgear]))
  assert_eq(owner.transfer_switch_uris().value(), Some([transfer]))
  assert_eq(reads, [site])

  let racks = owner.rack_pdus(client)
  guard racks.items is Value([a, b]) else {
    fail("expected ordered readable rack units")
  }
  assert_eq([a.resource.uri, b.resource.uri], [rack, available])
  assert_eq(a.power_capacity_va.value(), Some(6000UL))
  assert_true(a.equipment_type is Missing)
  assert_eq(racks.failures.length(), 1)
  assert_true(racks.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [site, rack, missing, available])

  assert_single_facility_distribution(owner.floor_pdus(client), floor, "0")
  assert_single_facility_distribution(owner.electrical_buses(client), bus, "0")
  assert_single_facility_distribution(owner.power_shelves(client), shelf, "0")
  assert_single_facility_distribution(owner.switchgear(client), switchgear, "0")
  assert_single_facility_distribution(
    owner.transfer_switches(client),
    transfer,
    "0",
  )
  assert_eq(reads, [
    site, rack, missing, available, floor, bus, shelf, switchgear, transfer,
  ])
}

///|
async test "a facility's absent power roles do not fall back to the domain or other roles" {
  let owner = parse_resource("/redfish/v1/Facilities/site", {
    "PowerDomains": { "@odata.id": "/redfish/v1/Facilities/site/PowerDomains" },
    "ElectricalBuses": [
      { "@odata.id": "/redfish/v1/PowerEquipment/ElectricalBuses/0" },
    ],
    "Links": {
      "PowerShelves": null,
      "Switchgear": [],
      "RackPDUs": [{ "@odata.id": "/redfish/v1/PowerEquipment/RackPDUs/0" }],
    },
  }).facility()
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
  assert_true(owner.floor_pdu_uris() is Missing)
  assert_true(owner.transfer_switch_uris() is Missing)
  assert_true(owner.electrical_buses(client).items is Null)
  assert_true(owner.power_shelves(client).items is Null)
  assert_true(owner.switchgear(client).items is Null)
  assert_true(owner.floor_pdus(client).items is Null)
  assert_true(owner.transfer_switches(client).items is Null)
  assert_eq(reads, [])
}
