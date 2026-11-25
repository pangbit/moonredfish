///|
async test "reservoir part catalog and filters are separate from other component scopes" {
  let tank = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B"
  let parts = tank + "/PartCatalog"
  let image = parts + "/image"
  let filters = tank + "/Strainers"
  let unavailable = filters + "/unavailable"
  let strainer = filters + "/B"
  let source = strainer + "/Sensors/pressure"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        tank,
        {
          "Assembly": {
            "@odata.id": Json::string(parts),
            "Id": "parts",
            "Assemblies": [
              {
                "MemberId": "0",
                "Model": "Demo vessel part",
                "BinaryDataURI": Json::string(image),
              },
            ],
          },
          "Filters": link(filters),
        },
      ),
      (
        parts,
        {
          "Id": "parts",
          "Assemblies": [{ "MemberId": "0", "Model": "Demo live vessel part" }],
        },
      ),
      (filters, { "Members": [link(unavailable), link(strainer)] }),
      (
        strainer,
        {
          "Id": "B",
          "Manufacturer": "Demo Cooling",
          "ServiceHours": 0,
          "DeltaLiquidPressurekPa": {
            "Reading": 0.25,
            "DataSourceUri": Json::string(source),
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
  let reservoir = client.get_reservoir(tank)
  assert_eq(reads, [tank])
  guard reservoir.assembly(client) is Value(inline) &&
    inline.members is Value([part]) else {
    fail("expected the local expanded reservoir catalog")
  }
  assert_eq(inline.resource.uri, parts)
  assert_eq(part.model.value(), Some("Demo vessel part"))
  assert_eq(part.binary_data_uri.value(), Some(image))
  assert_eq(reads, [tank])
  let inventory = reservoir.filters(client)
  guard inventory.items is Value([filter]) &&
    filter.delta_liquid_pressure_kpa is Value(pressure) else {
    fail("expected the reservoir's own filter pressure")
  }
  assert_eq(filter.resource.uri, strainer)
  assert_eq(filter.service_hours.value(), Some(0.0))
  assert_eq(pressure.reading.value(), Some(0.25))
  assert_eq(pressure.data_source_uri().value(), Some(source))
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  guard reservoir.assembly(client) is Value(live) &&
    live.members is Value([replacement]) else {
    fail("expected the declared reservoir catalog on an explicit refresh")
  }
  assert_eq(replacement.model.value(), Some("Demo live vessel part"))
  assert_eq(reads, [tank, filters, unavailable, strainer, parts])
}

///|
async test "missing reservoir catalog and null filters do not infer other owners" {
  let tank = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let reservoir = parse_resource(tank, { "Filters": null }).reservoir()
  assert_true(reservoir.assembly(client) is Missing)
  let filters = reservoir.filters(client)
  assert_true(filters.items is Null && filters.failures.is_empty())
  assert_eq(reads, [])
}
