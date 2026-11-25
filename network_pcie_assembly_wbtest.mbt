///|
async test "adapter and PCIe assembly catalogs belong to their advertised owners" {
  let rack = "/redfish/v1/Chassis/rack"
  let adapter = rack + "/NetworkAdapters/0"
  let card = rack + "/PCIeDevices/0"
  let cases = [(adapter, "DEMO-NIC"), (card, "DEMO-PCIE")]
  let resources : Map[String, Json] = Map([])
  let expected_reads : Array[String] = []
  for (uri, part_number) in cases {
    let catalog = uri + "/Parts/catalog"
    resources[uri] = { "Assembly": { "@odata.id": Json::string(catalog) } }
    resources[catalog] = {
      "Assemblies": [
        {
          "MemberId": "0",
          "PartNumber": Json::string(part_number),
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
    client.get(adapter).network_adapter().assembly(client),
    client.get(card).pcie_device().assembly(client),
  ]
  for i, result in catalogs {
    let (owner, expected) = cases[i]
    guard result is Value(assembly) && assembly.members is Value([part]) else {
      fail("expected each owner's declared part")
    }
    assert_eq(assembly.resource.uri, owner + "/Parts/catalog")
    assert_eq(assembly.reported_count.value(), Some(1))
    assert_eq(part.part_number.value(), Some(expected))
    assert_eq(part.binary_data_uri.value(), Some(owner + "/Parts/image"))
  }
  assert_eq(reads, expected_reads)
}

///|
async test "unreported adapter and PCIe assembly links do not trigger a read" {
  let rack = "/redfish/v1/Chassis/rack"
  let adapter = parse_resource(rack + "/NetworkAdapters/0", {}).network_adapter()
  let card = parse_resource(rack + "/PCIeDevices/0", { "Assembly": null }).pcie_device()
  let client = Client::from_inventory(Map([]))
  assert_true(adapter.assembly(client) is Missing)
  assert_true(card.assembly(client) is Null)
}
