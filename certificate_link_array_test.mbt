///|
async test "certificate link arrays use nil for absent null and empty lists" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  for
    raw in (
      [
        {},
        { "Links": null },
        { "Links": {} },
        { "Links": { "Certificates": null, "Subjects": null } },
        { "Links": { "Certificates": [], "Subjects": [] } },
      ] : Array[Json]) {
    let owner = @moonredfish.parse_resource("/redfish/v1/", raw)
    for
      result in [
        client.certificate_location_certificates(owner),
        client.certificate_subjects(owner),
      ] {
      assert_true(result.items is Null)
      assert_true(result.failures.is_empty())
    }
    assert_eq(owner.json, raw)
  }
}
