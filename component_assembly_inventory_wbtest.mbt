///|
async test "compute and storage catalog readers use only the separate declared assembly URI" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let dimm = "/redfish/v1/Systems/node/Memory/dimm0"
  let drive = "/redfish/v1/Chassis/rack/Drives/disk0"
  let controller = "/redfish/v1/Systems/node/Storage/array/Controllers/A"
  let cases = [
    (cpu, "Demo CPU package"),
    (dimm, "Demo DIMM board"),
    (drive, "Demo drive FRU"),
    (controller, "Demo cache board"),
  ]
  let resources : Map[String, Json] = Map([])
  let expected_reads : Array[String] = []
  for (uri, model) in cases {
    let catalog = uri + "/Parts/catalog"
    resources[uri] = { "Assembly": { "@odata.id": Json::string(catalog) } }
    resources[catalog] = {
      "Assemblies": [
        {
          "MemberId": "0",
          "Model": Json::string(model),
          "BinaryDataURI": Json::string(uri + "/Parts/image"),
        },
      ],
      "Assemblies@odata.count": 1,
    }
    expected_reads.push(uri)
    expected_reads.push(catalog)
  }
  let snapshot = Client::from_inventory(resources)
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let catalogs = [
    client.get(cpu).processor().assembly(client),
    client.get(dimm).memory().assembly(client),
    client.get(drive).drive().assembly(client),
    client.get(controller).storage_controller().assembly(client),
  ]
  let part_by_identity : Map[(String, String), String] = Map([])
  for i, item in catalogs {
    let (uri, expected_model) = cases[i]
    guard item is Value(assembly) && assembly.members is Value([part]) else {
      fail("expected a catalog specific to each component")
    }
    assert_eq(assembly.resource.uri, uri + "/Parts/catalog")
    assert_eq(assembly.reported_count.value(), Some(1))
    assert_eq(part.model.value(), Some(expected_model))
    assert_eq(part.binary_data_uri.value(), Some(uri + "/Parts/image"))
    guard part.member_id is Value(id) && part.model is Value(model) else {
      fail("expected each catalog to report the local member ID and model")
    }
    assert_eq(id, "0")
    part_by_identity[(assembly.resource.uri, id)] = model
  }
  assert_eq(part_by_identity.length(), cases.length())
  for (owner, model) in cases {
    assert_eq(
      part_by_identity.get((owner + "/Parts/catalog", "0")),
      Some(model),
    )
  }
  assert_eq(reads, expected_reads)
}

///|
async test "component part catalogs preserve missing and null and use one expanded result" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let path = cpu + "/Parts/catalog"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(cpu, {}).processor().assembly(client) is Missing)
  assert_true(
    parse_resource(cpu, { "Assembly": null }).memory().assembly(client) is Null,
  )
  let expanded = parse_resource(cpu, {
    "Assembly": {
      "@odata.id": Json::string(path),
      "Id": "parts",
      "Assemblies": [{ "MemberId": "0", "PartNumber": "DEMO-CPU" }],
    },
  }).processor()
  guard expanded.assembly(client) is Value(assembly) &&
    assembly.members is Value([part]) else {
    fail("expected one inline record")
  }
  assert_eq(part.part_number.value(), Some("DEMO-CPU"))
  try expanded.assembly(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the linked record to be unavailable after inline use")
  }
}
