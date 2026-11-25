///|
async test "a domain keeps rack and floor PDU declarations and requests independent" {
  let domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
  let rack = "/redfish/v1/PowerEquipment/RackPDUs/0"
  let unavailable = "/redfish/v1/PowerEquipment/RackPDUs/unavailable"
  let rack_spare = "/redfish/v1/PowerEquipment/RackPDUs/1"
  let floor = "/redfish/v1/PowerEquipment/FloorPDUs/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        domain,
        {
          "Links": {
            "RackPDUs": [link(rack), link(unavailable), link(rack_spare)],
            "FloorPDUs": [link(floor)],
            "PowerShelves": [
              link("/redfish/v1/PowerEquipment/PowerShelves/unrequested"),
            ],
          },
        },
      ),
      (
        rack,
        {
          "Id": "0",
          "EquipmentType": "RackPDU",
          "PowerCapacityVA": 6000,
          "Metrics": link(rack + "/Metrics"),
        },
      ),
      (rack_spare, { "Id": "1" }),
      (
        floor,
        {
          "Id": "0",
          "EquipmentType": "FloorPDU",
          "Status": { "Health": "Warning" },
        },
      ),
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
  assert_eq(
    owner.rack_pdu_uris().value(),
    Some([rack, unavailable, rack_spare]),
  )
  assert_eq(owner.floor_pdu_uris().value(), Some([floor]))
  assert_eq(reads, [domain])
  let rack_results = owner.rack_pdus(client)
  guard rack_results.items is Value([a, b]) else {
    fail("expected two readable rack devices in declared order")
  }
  assert_eq([a.resource.uri, b.resource.uri], [rack, rack_spare])
  assert_eq(a.power_capacity_va.value(), Some(6000UL))
  assert_true(b.equipment_type is Missing)
  assert_eq(rack_results.failures.length(), 1)
  assert_true(rack_results.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [domain, rack, unavailable, rack_spare])
  let floor_results = owner.floor_pdus(client)
  guard floor_results.items is Value([c]) else {
    fail("expected only the separate floor device")
  }
  assert_eq(c.resource.id, a.resource.id)
  assert_eq(c.resource.uri, floor)
  assert_eq(c.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(floor_results.failures.is_empty())
  assert_eq(reads, [domain, rack, unavailable, rack_spare, floor])
}

///|
async test "domain PDU views do not guess absent roles or read other equipment" {
  let domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
  let owner = parse_resource(domain, {
    "RackPDUs": [{ "@odata.id": "/redfish/v1/PowerEquipment/RackPDUs/0" }],
    "Links": {
      "FloorPDUs": null,
      "ElectricalBuses": [
        { "@odata.id": "/redfish/v1/PowerEquipment/ElectricalBuses/0" },
      ],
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
  assert_true(owner.rack_pdu_uris() is Missing)
  assert_true(owner.floor_pdu_uris() is Null)
  assert_true(owner.rack_pdus(client).items is Null)
  assert_true(owner.floor_pdus(client).items is Null)
  assert_eq(reads, [])
}
