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

///|
test "device lookup matches exact declarations across explicitly typed saved images" {
  let target = "/redfish/v1/Systems/A"
  let other = "/redfish/v1/Systems/a"
  let images : Map[String, Json] = {
    "/redfish/v1/Images/A": {
      "@odata.type": "#SoftwareInventory.v1_12_0.SoftwareInventory",
      "Active": false,
      "Links": { "ActiveTargets": [link(target), link(target)], "StagedTargets": [link(target)] },
      "RelatedItem": [link(target)],
    },
    "/redfish/v1/Images/B": {
      "@odata.type": "#SoftwareInventory.SoftwareInventory",
      "Links": { "ActiveTargets": [link(other)], "StagedTargets": [link(target)] },
    },
    "/redfish/v1/Images/C": {
      "@odata.type": "#SoftwareInventory.v1_1_0.SoftwareInventory",
      "RelatedItem": [link(target)],
    },
    "/redfish/v1/Images/flags": {
      "@odata.type": "#SoftwareInventory.v1_12_0.SoftwareInventory",
      "Active": true, "Staged": true,
      "Links": { "ActiveTargets": null, "StagedTargets": [] },
    },
    "/redfish/v1/Images/untyped": { "RelatedItem": [link(target)] },
    "/redfish/v1/Chassis/A": { "@odata.type": "#Chassis.Chassis", "RelatedItem": [link(target)] },
    "/redfish/v1/Images/failed": {
      "@odata.type": "#SoftwareInventory.SoftwareInventory",
      "error": { "code": "Demo.ReadFailed" }, "RelatedItem": [link(target)],
    },
  }
  assert_eq(images_for_target_json(images, target), {
    "schema_version": 1, "target": Json::string(target),
    "by_image": {
      "/redfish/v1/Images/A": ["ActiveTargets", "StagedTargets", "RelatedItem"],
      "/redfish/v1/Images/B": ["StagedTargets"],
      "/redfish/v1/Images/C": ["RelatedItem"],
    },
  })
  assert_eq(images_for_target_json(images, other), {
    "schema_version": 1, "target": Json::string(other),
    "by_image": { "/redfish/v1/Images/B": ["ActiveTargets"] },
  })
  assert_eq(images_for_target_json(images, "/redfish/v1/Systems/B"), {
    "schema_version": 1, "target": "/redfish/v1/Systems/B", "by_image": {},
  })
}
