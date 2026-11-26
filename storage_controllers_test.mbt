///|
async test "missing controller collections do not imply a controller inventory" {
  let shelf = "/redfish/v1/Storage/shelf"
  let client = @moonredfish.Client::from_inventory(Map([]))
  let bodies : Array[Json] = [
    { "StorageControllers": [{ "MemberId": "legacy" }] },
    { "Controllers": null },
  ]
  for body in bodies {
    let storage = @moonredfish.parse_resource(shelf, body).storage()
    let result = storage.controllers(client)
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
}

///|
async test "modern controllers keep their own reported identity and interface properties" {
  let uri = "/redfish/v1/Storage/demo"
  let page = uri + "/Controllers"
  let a = page + "/A"
  let b = page + "/B"
  let link = (p : String) => ({ "@odata.id": Json::string(p) } : Json)
  let body : Json = {
    "Controllers": link(page),
    "StorageControllers": [{
      "MemberId": "B", "Manufacturer": "Embedded", "PartNumber": "embedded-part",
      "SpeedGbps": 12,
      "SKU": "embedded-stock", "SerialNumber": "embedded-serial", "AssetTag": "embedded-tag",
    }],
  }
  let client = @moonredfish.Client::from_inventory(Map([
    (page, { "Members": [link(a), link(b)] }),
    (a, {
      "Id": "A", "Manufacturer": " Demo Controller Works ", "PartNumber": "0004-PN",
      "IsLogical": false, "SpeedGbps": 22.5,
      "PCIeInterface": { "PCIeType": "Gen4", "MaxPCIeType": "Gen5", "LanesInUse": 4, "MaxLanes": 8 },
      "SKU": "0003-SKU", "SerialNumber": "0006-SYN", "AssetTag": " 0007-DEMO ",
    }),
    (b, { "Id": "B", "Model": "Controller B" }),
  ]))
  let linked = @moonredfish.parse_resource(uri, body).storage().controllers(client)
  guard linked.items is Value([first, second]) else { fail("expected two modern controllers") }
  assert_true(linked.failures.is_empty())
  assert_true(first.manufacturer() is Value(" Demo Controller Works "))
  assert_true(first.part_number() is Value("0004-PN"))
  assert_true(first.sku() is Value("0003-SKU"))
  assert_true(first.serial_number() is Value("0006-SYN"))
  assert_true(first.asset_tag() is Value(" 0007-DEMO "))
  assert_true(first.is_logical() is Value(false))
  assert_true(first.speed_gbps() is Value(22.5))
  guard first.pcie_interface() is Value(host) else { fail("expected the host PCIe interface") }
  assert_true(host.pcie_type is Value("Gen4") && host.max_pcie_type is Value("Gen5"))
  assert_true(host.lanes_in_use is Value(4) && host.max_lanes is Value(8))
  assert_eq(second.resource.uri, b)
  assert_true(second.is_logical() is Missing && second.speed_gbps() is Missing)
  assert_true(second.pcie_interface() is Missing)
  for field in [second.manufacturer(), second.part_number(), second.sku(),
                second.serial_number(), second.asset_tag()] {
    assert_true(field is Missing)
  }
  let partial = @moonredfish.parse_resource(b, {
    "Manufacturer": "", "PartNumber": null, "SerialNumber": "", "AssetTag": null,
  }).storage_controller()
  assert_true(partial.manufacturer() is Value("") && partial.serial_number() is Value(""))
  assert_true(partial.part_number() is Null && partial.asset_tag() is Null && partial.sku() is Missing)
}

///|
test "controller type, storage bus speed and host PCIe interface retain independent presence" {
  let path = "/redfish/v1/Storage/demo/Controllers/C"
  let unset = @moonredfish.parse_resource(path, {
    "IsLogical": null, "SpeedGbps": null, "PCIeInterface": null,
  }).storage_controller()
  assert_true(unset.is_logical() is Null && unset.speed_gbps() is Null)
  assert_true(unset.pcie_interface() is Null)
  let logical = @moonredfish.parse_resource(path, {
    "IsLogical": true, "SpeedGbps": 0, "PCIeInterface": {},
  }).storage_controller()
  assert_true(logical.is_logical() is Value(true) && logical.speed_gbps() is Value(0.0))
  guard logical.pcie_interface() is Value(empty) else { fail("expected an empty PCIe interface") }
  assert_true(empty.pcie_type is Missing && empty.max_pcie_type is Missing)
  assert_true(empty.lanes_in_use is Missing && empty.max_lanes is Missing)
  let partial = @moonredfish.parse_resource(path, {
    "PCIeInterface": { "LanesInUse": 0, "PCIeType": "FutureGeneration", "MaxLanes": null },
  }).storage_controller()
  assert_true(partial.speed_gbps() is Missing && partial.is_logical() is Missing)
  guard partial.pcie_interface() is Value(host) else { fail("expected reported host PCIe fields") }
  assert_true(host.pcie_type is Value("FutureGeneration") && host.max_pcie_type is Missing)
  assert_true(host.lanes_in_use is Value(0) && host.max_lanes is Null)
}
