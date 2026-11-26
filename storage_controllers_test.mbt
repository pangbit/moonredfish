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
async test "modern controllers keep their own reported asset strings" {
  let uri = "/redfish/v1/Storage/demo"
  let page = uri + "/Controllers"
  let a = page + "/A"
  let b = page + "/B"
  let link = (p : String) => ({ "@odata.id": Json::string(p) } : Json)
  let body : Json = {
    "Controllers": link(page),
    "StorageControllers": [{
      "MemberId": "B", "Manufacturer": "Embedded", "PartNumber": "embedded-part",
      "SKU": "embedded-stock", "SerialNumber": "embedded-serial", "AssetTag": "embedded-tag",
    }],
  }
  let client = @moonredfish.Client::from_inventory(Map([
    (page, { "Members": [link(a), link(b)] }),
    (a, {
      "Id": "A", "Manufacturer": " Demo Controller Works ", "PartNumber": "0004-PN",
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
  assert_eq(second.resource.uri, b)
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
