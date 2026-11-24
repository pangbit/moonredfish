///|
async test "unadvertised account Keys and an empty direct link need no request" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [{}, { "Keys": null }, { "Keys": {} }, { "Keys": { "@odata.id": "" } }] :
      Array[Json]) {
    let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw)
    let result = client.account_keys(account)
    assert_true(result.items is Null)
    assert_eq(result.failures.length(), 0)
  }
  let result : @moonredfish.KeyCollection = client.list_referenced_keys("")
  assert_true(result.items is Null)
  assert_eq(result.failures.length(), 0)
}
