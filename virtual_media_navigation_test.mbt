///|
async test "empty media collections and absent owner links yield nil without GET" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let direct = client.list_referenced_virtual_media("")
  assert_true(direct.items is Null)
  assert_eq(direct.failures.length(), 0)
  for
    raw in (
      [
        {},
        { "VirtualMedia": null },
        { "VirtualMedia": {} },
        { "VirtualMedia": { "@odata.id": "", "href": "" } },
      ] : Array[Json]) {
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    let result = client.virtual_media(owner)
    assert_true(result.items is Null)
    assert_eq(result.failures.length(), 0)
    assert_eq(owner.json, raw)
  }
}

///|
async test "client certificate nil links do not select server certificates or Image" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for link in ([null, {}, { "@odata.id": "", "href": "" }] : Array[Json]) {
    let raw : Json = {
      "ClientCertificates": link,
      "Certificates": { "@odata.id": "/redfish/v1/MustNotFetch" },
      "Image": "https://media.example.invalid/MustNotFetch",
    }
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    let result = client.virtual_media_client_certificates(owner)
    assert_true(result.items is Null)
    assert_eq(result.failures.length(), 0)
    assert_eq(owner.json, raw)
  }
  let absent = client.virtual_media_client_certificates(
    @moonredfish.parse_resource("/redfish/v1/", {
      "Certificates": { "@odata.id": "/redfish/v1/MustNotFetch" },
    }),
  )
  assert_true(absent.items is Null)
  assert_eq(absent.failures.length(), 0)
}
