///|
test "controller firmware retains archive declarations and unverified captures" {
  let owner = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
  let key = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let untyped : Json = { "Version": "unverified" }
  let malformed : Json = {
    "@odata.type": "#SoftwareInventory.SoftwareInventory",
    "Version": 12,
  }
  let bodies : Map[String, Json] = Map([(key, untyped)])
  for
    state in ([{}, { "Controllers": null }, { "Controllers": [] }] : Array[Json]) {
    bodies[owner] = state
    assert_eq(controller_firmware_json(bodies, owner), {
      "schema_version": 1,
      "adapter": Json::string(owner),
      "firmware": state,
    })
  }
  bodies[owner] = {
    "Controllers": [
      null,
      {},
      { "Links": { "ActiveSoftwareImage": null, "SoftwareImages": [] } },
    ],
  }
  guard controller_firmware_json(bodies, owner)
    is { "firmware": { "Controllers": Array(rows), .. }, .. } else {
    fail("expected controller rows")
  }
  assert_eq(Json::array(rows), [
    null,
    {},
    { "ActiveSoftwareImage": null, "SoftwareImages": [] },
  ])
  assert_eq(saved_image(bodies, key), {
    "key": Json::string(key),
    "capture": "unverified_type",
  })
  bodies[key] = malformed
  assert_eq(saved_image(bodies, key), {
    "key": Json::string(key),
    "capture": "invalid_record",
  })
}

///|
test "controller package names never select an image or fill an absent declaration" {
  let owner = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
  let a = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let b = "/redfish/v1/UpdateService/FirmwareInventory/B"
  let lower = "/redfish/v1/UpdateService/FirmwareInventory/a"
  let link = (key : String) => ({ "@odata.id": Json::string(key) } : Json)
  let body : Json = {
    "Controllers": [
      {
        "FirmwarePackageVersion": "demo",
        "Links": {
          "ActiveSoftwareImage": link(b),
          "SoftwareImages": [link(a), null, link(lower)],
        },
      },
      {
        "FirmwarePackageVersion": "demo",
        "Links": { "ActiveSoftwareImage": link(a) },
      },
      {
        "FirmwarePackageVersion": "demo",
        "Links": { "SoftwareImages": [link(a)] },
      },
    ],
  }
  let resources : Map[String, Json] = Map([
    (owner, body),
    (
      a,
      { "@odata.type": "#SoftwareInventory.SoftwareInventory", "Version": "A1" },
    ),
    (
      b,
      { "@odata.type": "#SoftwareInventory.SoftwareInventory", "Version": "B2" },
    ),
  ])
  let aa : Json = {
    "key": Json::string(a),
    "capture": "captured",
    "Version": "A1",
  }
  let bb : Json = {
    "key": Json::string(b),
    "capture": "captured",
    "Version": "B2",
  }
  let absent : Json = { "key": Json::string(lower), "capture": "not_captured" }
  guard controller_firmware_json(resources, owner)
    is { "firmware": { "Controllers": Array(rows), .. }, .. } else {
    fail("missing declared rows")
  }
  assert_eq(Json::array(rows), [
    {
      "FirmwarePackageVersion": "demo",
      "ActiveSoftwareImage": bb,
      "SoftwareImages": [aa, null, absent],
    },
    { "FirmwarePackageVersion": "demo", "ActiveSoftwareImage": aa },
    { "FirmwarePackageVersion": "demo", "SoftwareImages": [aa] },
  ])
}
