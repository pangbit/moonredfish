///|
async test "volume collection keeps readable volumes when a member is missing" {
  let client = Client::new("https://127.0.0.1")
  let page = "/redfish/v1/Systems/Synthetic/Storage/1/Volumes"
  let next = page + "?$skip=2"
  let missing = page + "/missing"
  let requests : Array[String] = []
  let result = client.collect_typed_resources(
    page,
    Resource::volume,
    (uri, _) => {
      requests.push(uri)
      if uri == page {
        parse_resource(uri, {
          "Members": [
            { "Id": "first", "RAIDType": "RAID1" },
            { "@odata.id": @json.to_json(missing) },
          ],
          "Members@odata.nextLink": @json.to_json(next),
        })
      } else if uri == next {
        parse_resource(uri, {
          "Members": [{ "Id": "second", "RAIDType": "RAID5" }],
        })
      } else if uri == missing {
        raise HttpStatus(404)
      } else {
        fail("unexpected collection request")
      }
    },
    "inline resource reports extended error information",
    [],
  )
  guard result.items is Value(volumes) else {
    fail("expected readable volumes")
  }
  assert_eq(volumes.map(volume => volume.resource.id), [
    Some("first"),
    Some("second"),
  ])
  assert_eq(volumes.map(volume => volume.raid_type.value()), [
    Some("RAID1"),
    Some("RAID5"),
  ])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_true(result.collection_error() is Some(_))
  assert_eq(requests, [page, next, missing])
}

///|
async test "storage volume navigation handles absent and unsafe collection links" {
  let client = Client::new("https://127.0.0.1")
  let uri = "/redfish/v1/Systems/Synthetic/Storage/1"
  let bodies : Array[Json] = [
    {},
    { "Volumes": null },
    { "Volumes": { "@odata.id": "" } },
  ]
  for body in bodies {
    let result = parse_resource(uri, body).storage().volumes(client)
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
  let result = parse_resource(uri, {
      "Volumes": { "@odata.id": "/outside", "href": "/redfish/v1/DoNotFollow" },
    })
    .storage()
    .volumes(client)
  assert_true(result.items is Null)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get("/outside") is Some(InvalidPath))
}
