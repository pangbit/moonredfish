///|
async test "absent certificate collection links yield nil with no failures or GET" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        { "Certificates": null },
        { "Certificates": { "@odata.id": "", "href": "" } },
      ] : Array[Json]) {
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    let result = client.certificates(owner)
    assert_true(result.items is Null)
    assert_eq(result.failures.length(), 0)
    assert_eq(owner.json, raw)
  }
}

///|
async test "Boot certificate nil navigation does not follow top-level Certificates" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        { "Certificates": { "@odata.id": "/redfish/v1/MustNotFetch" } },
        {
          "Boot": null,
          "Certificates": { "@odata.id": "/redfish/v1/MustNotFetch" },
        },
        {
          "Boot": { "Certificates": null },
          "Certificates": { "@odata.id": "/redfish/v1/MustNotFetch" },
        },
      ] : Array[Json]) {
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    let result = client.boot_certificates(owner)
    assert_true(result.items is Null)
    assert_eq(result.failures.length(), 0)
    assert_eq(owner.json, raw)
  }
}
