///|
async test "facility and domain managing peers are read independently without equipment" {
  let facility = "/redfish/v1/Facilities/site"
  let domain = facility + "/Power/Inventory/B"
  let facilities_manager = "/redfish/v1/Managers/facilities"
  let shared = "/redfish/v1/Managers/shared"
  let unavailable = "/redfish/v1/Managers/unavailable"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        facility,
        {
          "Links": {
            "ManagedBy": [
              link(facilities_manager),
              link(unavailable),
              link(shared),
            ],
            "ContainsChassis": [link("/redfish/v1/Chassis/rack")],
          },
          "PowerDomains": link(facility + "/Power/Inventory"),
        },
      ),
      (
        domain,
        {
          "Links": {
            "ManagedBy": [link(shared)],
            "RackPDUs": [link("/redfish/v1/PowerEquipment/Rack/0")],
          },
        },
      ),
      (
        facilities_manager,
        {
          "Id": "facilities",
          "ManagerType": "ManagementController",
          "ManagerDiagnosticData": link(facilities_manager + "/DiagnosticData"),
        },
      ),
      (shared, { "Id": "shared", "ManagerType": "EnclosureManager" }),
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
  let site = client.get_facility(facility)
  let area = client.get_power_domain(domain)
  assert_eq(
    site.managing_manager_uris().value(),
    Some([facilities_manager, unavailable, shared]),
  )
  assert_eq(area.managing_manager_uris().value(), Some([shared]))
  assert_eq(reads, [facility, domain])
  let from_site = site.managing_managers(client)
  guard from_site.items is Value([a, b]) else {
    fail("expected readable facility managers")
  }
  assert_eq([a.resource.uri, b.resource.uri], [facilities_manager, shared])
  assert_eq(a.manager_type.value(), Some("ManagementController"))
  assert_eq(from_site.failures.length(), 1)
  assert_true(from_site.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [facility, domain, facilities_manager, unavailable, shared])
  let from_area = area.managing_managers(client)
  guard from_area.items is Value([c]) else {
    fail("expected exactly one explicitly named domain manager")
  }
  assert_eq(c.resource.uri, shared)
  assert_eq(c.manager_type.value(), Some("EnclosureManager"))
  assert_true(from_area.failures.is_empty())
  assert_eq(reads, [
    facility, domain, facilities_manager, unavailable, shared, shared,
  ])
}

///|
async test "domain manager absence never inherits the owning facility's links" {
  let facility = "/redfish/v1/Facilities/site"
  let domain = facility + "/Power/Inventory/B"
  let managing = { "@odata.id": "/redfish/v1/Managers/facilities" }
  let site = parse_resource(facility, { "Links": { "ManagedBy": [managing] } }).facility()
  let area = parse_resource(domain, { "ManagedBy": [managing] }).power_domain()
  let unknown_site = parse_resource(facility, { "Links": { "ManagedBy": null } }).facility()
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(site.managing_manager_uris() is Value([_]))
  assert_true(area.managing_manager_uris() is Missing)
  assert_true(unknown_site.managing_manager_uris() is Null)
  assert_true(area.managing_managers(client).items is Null)
  assert_true(unknown_site.managing_managers(client).items is Null)
  assert_eq(reads, [])
}
