///|
test "a controller's declared batteries keep their order even when some bodies are unavailable" {
  let owner = "/redfish/v1/Storage/S/Controllers/A"
  let prefix = "/redfish/v1/Chassis/C/PowerSubsystem/Batteries/"
  let good = prefix + "02"
  let absent = prefix + "absent"
  let untyped = prefix + "untyped"
  let other = prefix + "other"
  let failed = prefix + "failed"
  let link = (key : String) => ({ "@odata.id": Json::string(key) } : Json)
  let controller : Json = {
    "@odata.type": "#StorageController.v1_6_0.StorageController",
    "Links": { "Batteries": [
      link(good), link(absent), link(untyped), link(other), link(failed), null, link(good),
    ] },
  }
  let records : Map[String, Json] = Map([
    (owner, controller),
    (good, { "@odata.type": "#Battery.Battery", "ChargeState": "Idle" }),
    (untyped, { "ChargeState": "Charging" }),
    (other, { "@odata.type": "#Chassis.Chassis" }),
    (failed, { "error": { "code": "Demo.ReadFailed" } }),
    (prefix + "neighbor", {
      "@odata.type": "#Battery.Battery",
      "Links": { "StorageControllers": [link(owner)] },
    }),
  ])
  assert_eq(saved_controller_batteries(records, owner), [
    "\"\{good}\" | Battery ChargeState=\"Idle\"",
    "\"\{absent}\" | unknown (not captured)",
    "\"\{untyped}\" | unknown (expected Battery)",
    "\"\{other}\" | unknown (expected Battery)",
    "\"\{failed}\" | unknown (saved error)",
    "unknown (unreadable battery link)",
    "\"\{good}\" | Battery ChargeState=\"Idle\"",
  ])
}

///|
test "missing null and empty controller battery declarations remain distinct" {
  let owner = "/redfish/v1/Storage/S/Controllers/A"
  for (links, expected) in ([
    ({}, "not reported"),
    ({ "Batteries": null }, "null"),
    ({ "Batteries": [] }, "[]"),
  ] : Array[(Json, String)]) {
    let body : Json = { "@odata.type": "#StorageController.StorageController", "Links": links }
    assert_eq(saved_controller_batteries(Map([(owner, body)]), owner), [
      "Links.Batteries: " + expected,
    ])
  }
}
