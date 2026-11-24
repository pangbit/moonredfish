///|
fn drive_volume_fixture(
  replies : Map[String, (Int32, String)],
  requests : Array[String],
) -> Client raise RedfishError {
  let client = Client::new("https://127.0.0.1")
  {
    ..client,
    resource_get: (_, uri, _, _) => {
      requests.push(uri)
      guard replies.get(uri) is Some((code, body)) else {
        fail("unexpected drive inventory URI: " + uri)
      }
      let response : @http.Response = {
        code,
        reason: "",
        headers: {},
        cookies: [],
      }
      (response, @utf8.encode(body))
    },
  }
}

///|
async test "drive inventory follows the advertised volume URIs and attributes a middle 404" {
  let drive_uri = "/redfish/v1/Drives/disk"
  let base = "/redfish/v1/Storage/demo/Volumes/"
  let first = base + "7"
  let missing = base + "5"
  let last = base + "2"
  let body : Json = {
    "Id": "disk",
    "CapacityBytes": 1048576,
    "BlockSizeBytes": 4096,
    "CapableSpeedGbs": 22.5,
    "NegotiatedSpeedGbs": 12,
    "Links": {
      "Volumes": [
        { "@odata.id": @json.to_json(first) },
        { "@odata.id": @json.to_json(missing) },
        { "@odata.id": @json.to_json(last) },
      ],
    },
  }
  let requests = []
  let client = drive_volume_fixture(
    Map([
      (drive_uri, (200, body.stringify())),
      (first, (200, "{\"Id\":\"7\",\"RAIDType\":\"RAID1\"}")),
      (missing, (404, "{}")),
      (last, (200, "{\"Id\":\"2\",\"RAIDType\":\"RAID5\"}")),
    ]),
    requests,
  )
  let drive = client.get(drive_uri).drive()
  assert_eq(drive.capacity_bytes.value(), Some(1048576.0))
  assert_eq(drive.block_size_bytes().value(), Some(4096L))
  assert_eq(drive.capable_speed_gbps().value(), Some(22.5))
  assert_eq(drive.negotiated_speed_gbps().value(), Some(12.0))
  let result = drive.volumes(client)
  guard result.items is Value(volumes) else {
    fail("expected two readable volumes")
  }
  assert_eq(volumes.map(volume => volume.resource.uri), [first, last])
  assert_eq(volumes.map(volume => volume.resource.id), [Some("7"), Some("2")])
  assert_eq(volumes.map(volume => volume.raid_type.value()), [
    Some("RAID1"),
    Some("RAID5"),
  ])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(requests, [drive_uri, first, missing, last])
  requests.clear()
  try client.drive_volumes(drive.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("strict navigation should stop at the missing volume")
  }
  assert_eq(requests, [first, missing])
}

///|
async test "absent or empty drive associations require no volume requests" {
  let requests = []
  let client = drive_volume_fixture(Map([]), requests)
  let cases : Array[(Json, String)] = [
    ({}, "missing"),
    ({ "Links": {} }, "missing"),
    (
      { "Links": { "Storage": { "@odata.id": "/redfish/v1/Storage/demo" } } },
      "missing",
    ),
    ({ "Links": { "Volumes": null } }, "null"),
    ({ "Links": { "Volumes": [] } }, "empty"),
  ]
  for (body, expected) in cases {
    let drive = parse_resource("/redfish/v1/Drives/disk", body).drive()
    match client.drive_volumes(drive.resource) {
      Missing => assert_eq(expected, "missing")
      Null => assert_eq(expected, "null")
      Value([]) => assert_eq(expected, "empty")
      _ => fail("unexpected volume")
    }
    let partial = drive.volumes(client)
    assert_true(partial.items is Null)
    assert_true(partial.failures.is_empty())
  }
  assert_true(requests.is_empty())
}

///|
async test "a repeated drive volume link follows each reader's ordering contract" {
  let uri = "/redfish/v1/Storage/demo/Volumes/7"
  let drive = parse_resource("/redfish/v1/Drives/disk", {
    "Links": {
      "Volumes": [
        { "@odata.id": @json.to_json(uri) },
        { "@odata.id": @json.to_json(uri) },
      ],
    },
  }).drive()
  let requests = []
  let client = drive_volume_fixture(
    Map([(uri, (200, "{\"Id\":\"7\"}"))]),
    requests,
  )
  guard client.drive_volumes(drive.resource) is Value([volume]) else {
    fail("expected one volume from the strict reader")
  }
  assert_eq(volume.resource.uri, uri)
  assert_eq(requests, [uri])
  requests.clear()
  let result = drive.volumes(client)
  guard result.items is Value(volumes) else { fail("expected repeated volume") }
  assert_eq(volumes.map(volume => volume.resource.uri), [uri, uri])
  assert_true(result.failures.is_empty())
  assert_eq(requests, [uri, uri])
}
