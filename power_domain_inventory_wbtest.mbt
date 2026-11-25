///|
async test "power domains read only the facility's declared collection and continuation" {
  let facility_uri = "/redfish/v1/Facilities/catalog/B"
  let catalog = facility_uri + "/Power/Inventory"
  let page = catalog + "?cursor=next"
  let primary = catalog + "/B"
  let unavailable = catalog + "/unavailable"
  let secondary = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        facility_uri,
        {
          "PowerDomains": link(catalog),
          "Links": {
            "ContainsFacilities": [link("/redfish/v1/Facilities/other")],
          },
        },
      ),
      (
        catalog,
        {
          "Members": [link(primary), link(unavailable)],
          "Members@odata.nextLink": Json::string(page),
        },
      ),
      (page, { "Members": [link(secondary)] }),
      (
        primary,
        {
          "Id": "B",
          "Name": "Demo primary domain",
          "Status": {
            "Health": "OK",
            "HealthRollup": "Warning",
            "State": "Enabled",
          },
          "Links": {
            "RackPDUs": [link("/redfish/v1/PowerEquipment/RackPDUs/0")],
          },
        },
      ),
      (
        secondary,
        {
          "Id": "A",
          "Name": "Demo secondary domain",
          "Status": { "Health": null, "State": "VendorStandby" },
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
  let owner = client.get_facility(facility_uri)
  assert_eq(owner.power_domains_uri().value(), Some(catalog))
  assert_eq(reads, [facility_uri])
  let result = owner.power_domains(client)
  guard result.items is Value([a, b]) else {
    fail("expected ordered domain results from both pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [primary, secondary])
  assert_eq(a.resource.name, Some("Demo primary domain"))
  let state = a.status.value().unwrap()
  assert_eq(state.health.value(), Some("OK"))
  assert_eq(state.health_rollup.value(), Some("Warning"))
  assert_eq(state.state.value(), Some("Enabled"))
  assert_true(b.status.value().unwrap().health is Null)
  assert_eq(b.status.value().unwrap().state.value(), Some("VendorStandby"))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [
    facility_uri, catalog, page, primary, unavailable, secondary,
  ])
  assert_eq(client.get_power_domain(secondary).resource.uri, secondary)
  assert_eq(reads, [
    facility_uri, catalog, page, primary, unavailable, secondary, secondary,
  ])
}

///|
async test "absent domain collection does not fall back and an explicit URI is independently supported" {
  let facility_uri = "/redfish/v1/Facilities/catalog/B"
  let catalog = facility_uri + "/Power/Inventory"
  let domain = catalog + "/0"
  let archive = Client::from_inventory(
    Map([
      (catalog, { "Members": [{ "@odata.id": Json::string(domain) }] }),
      (domain, { "Id": "0", "Status": null }),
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
  let missing = parse_resource(facility_uri, {
    "Links": { "PowerDomains": { "@odata.id": Json::string(catalog) } },
  }).facility()
  let unset = parse_resource(facility_uri, { "PowerDomains": null }).facility()
  assert_true(missing.power_domains_uri() is Missing)
  assert_true(unset.power_domains_uri() is Null)
  assert_true(missing.power_domains(client).items is Null)
  assert_true(unset.power_domains(client).items is Null)
  assert_eq(reads, [])
  let explicit = client.list_referenced_power_domains(catalog)
  guard explicit.items is Value([result]) else {
    fail("expected a single domain from the supplied URI")
  }
  assert_eq(result.resource.uri, domain)
  assert_true(result.status is Null)
  assert_true(parse_resource(domain, {}).power_domain().status is Missing)
  assert_eq(reads, [catalog, domain])
}
