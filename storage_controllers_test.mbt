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
