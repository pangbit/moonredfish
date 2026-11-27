///|
test "firmware target stages retain overlapping declarations and exact target keys" {
  let key = "/redfish/v1/UpdateService/FirmwareInventory/demo"
  let a = "/redfish/v1/Systems/A"
  let b = "/redfish/v1/Systems/a"
  let c = "/redfish/v1/Systems/C"
  let body : Json = {
    "@odata.type": "#SoftwareInventory.v1_12_0.SoftwareInventory",
    "Active": false,
    "Staged": true,
    "Links": {
      "ActiveTargets": [link(a), link(a)],
      "StagedTargets": [link(b), link(a)],
    },
    "RelatedItem": [link(c)],
  }
  let report = target_stages_json(Map([(key, body)]), key)
  let roles : Map[String, Json] = Map([
    (a, ["ActiveTargets", "StagedTargets"]),
    (b, ["StagedTargets"]),
    (c, ["RelatedItem"]),
  ])
  assert_eq(report, {
    "schema_version": 1,
    "image": Json::string(key),
    "image_flags": { "Active": false, "Staged": true },
    "declarations": {
      "ActiveTargets": @json.to_json([a, a]),
      "StagedTargets": @json.to_json([b, a]),
      "RelatedItem": @json.to_json([c]),
    },
    "by_target": Json::object(roles),
  })
}

///|
test "firmware flags alone cannot supply a target and unavailable lists stay distinct" {
  let key = "/redfish/v1/UpdateService/FirmwareInventory/demo"
  for
    (body, declarations) in (
      [
        ({ "Active": true, "Staged": true }, {}),
        (
          { "Links": { "ActiveTargets": [], "StagedTargets": null } },
          { "ActiveTargets": [], "StagedTargets": null },
        ),
        (
          { "Links": { "ActiveTargets": null }, "RelatedItem": [] },
          { "ActiveTargets": null, "RelatedItem": [] },
        ),
      ] : Array[(Json, Json)]) {
    guard body is Object(fields) else { fail("test record must be an object") }
    fields["@odata.type"] = Json::string("#SoftwareInventory.SoftwareInventory")
    let report = target_stages_json(Map([(key, body)]), key)
    guard report is { "declarations": reported, "by_target": indexed, .. } else {
      fail("missing report")
    }
    assert_eq(reported, declarations)
    assert_eq(indexed, Json::object({}))
  }
}
