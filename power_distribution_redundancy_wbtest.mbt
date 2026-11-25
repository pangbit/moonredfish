///|
async test "mains and distribution redundancy are separate declared shapes without lookups" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B"
  let first = path + "/Inputs/B"
  let second = path + "/Inputs/A"
  let standby = "/redfish/v1/PowerEquipment/site/Rack/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        path,
        {
          "Id": "B",
          "Status": { "Health": "OK" },
          "MainsRedundancy": {
            "GroupName": "Input pair",
            "RedundancyGroup": [link(second), link(first)],
            "Status": { "Health": "Warning" },
          },
          "PowerDistributionRedundancy": [
            {
              "GroupName": "Backup unit",
              "RedundancyGroup": [link(path), link(standby)],
              "Status": { "Health": "OK" },
            },
            { "GroupName": "Secondary pair", "RedundancyGroup": [] },
          ],
          "PowerSupplyRedundancy": [{ "GroupName": "Not a substitute" }],
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let pdu = client.get_power_distribution(path)
  guard pdu.mains_redundancy() is Value(inputs) &&
    pdu.distribution_redundancy() is Value([backup, secondary]) &&
    pdu.status is Value(unit_health) &&
    inputs.status is Value(input_health) &&
    backup.status is Value(backup_health) else {
    fail("expected independent mains and distribution groups")
  }
  assert_eq(inputs.group_name.value(), Some("Input pair"))
  assert_eq(inputs.member_links.value(), Some([second, first]))
  assert_eq(input_health.health.value(), Some("Warning"))
  assert_eq(unit_health.health.value(), Some("OK"))
  assert_eq(backup.group_name.value(), Some("Backup unit"))
  assert_eq(backup.member_links.value(), Some([path, standby]))
  assert_eq(backup_health.health.value(), Some("OK"))
  assert_eq(secondary.group_name.value(), Some("Secondary pair"))
  assert_true(
    secondary.member_links is Value([]) && secondary.status is Missing,
  )
  assert_eq(reads, [path])
}

///|
test "power redundancy does not guess a group shape or use the legacy PSU group" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/A"
  let pdu = parse_resource(path, {
    "MainsRedundancy": null,
    "PowerSupplyRedundancy": [{ "GroupName": "Not a substitute" }],
  }).power_distribution()
  assert_true(pdu.mains_redundancy() is Null)
  assert_true(pdu.distribution_redundancy() is Missing)
  let wrong = parse_resource(path, { "MainsRedundancy": [] }).power_distribution()
  try wrong.mains_redundancy() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a single object for mains redundancy")
  }
}
