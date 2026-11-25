///|
async test "chassis assembly inventory retains ordered part records without fetching binary images" {
  let chassis = "/redfish/v1/Chassis/rack"
  let assembly = chassis + "/Parts/catalog"
  let source = chassis + "/Parts/board-image"
  let snapshot = Client::from_inventory(
    Map([
      (chassis, { "Assembly": { "@odata.id": Json::string(assembly) } }),
      (
        assembly,
        {
          "Id": "catalog",
          "Assemblies@odata.count": 4,
          "Assemblies": [
            {
              "MemberId": "0",
              "Model": "Demo system board",
              "PartNumber": "DEMO-B-1",
              "SKU": "DEMO-BOARD-SKU",
              "SerialNumber": "SYNTHETIC-0001",
              "SparePartNumber": "DEMO-B-SPARE",
              "Producer": "Demo factory",
              "Vendor": "Demo supplier",
              "Version": "2",
              "EngineeringChangeLevel": "B",
              "ISOCountryCodeOfOrigin": "US",
              "ProductionDate": "2025-01-01T00:00:00Z",
              "PhysicalContext": "SystemBoard",
              "BinaryDataURI": Json::string(source),
              "Replaceable": true,
              "Location": { "PartLocation": { "ServiceLabel": "System board" } },
              "Status": { "Health": "OK" },
            },
            {
              "MemberId": "1",
              "Model": "Demo backplane",
              "SerialNumber": null,
              "Replaceable": false,
              "Status": { "Health": "Warning" },
            },
          ],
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
  guard client.get(chassis).chassis_info().assembly(client) is Value(result) &&
    result.members is Value([board, backplane]) else {
    fail("expected both embedded parts")
  }
  assert_eq(result.resource.uri, assembly)
  assert_eq(result.reported_count.value(), Some(4))
  assert_eq([board.member_id.value(), backplane.member_id.value()], [
    Some("0"),
    Some("1"),
  ])
  for
    pair in [
      (board.model, "Demo system board"),
      (board.part_number, "DEMO-B-1"),
      (board.sku, "DEMO-BOARD-SKU"),
      (board.serial_number, "SYNTHETIC-0001"),
      (board.spare_part_number, "DEMO-B-SPARE"),
      (board.producer, "Demo factory"),
      (board.vendor, "Demo supplier"),
      (board.version, "2"),
      (board.engineering_change_level, "B"),
      (board.country_code_of_origin, "US"),
      (board.production_date, "2025-01-01T00:00:00Z"),
      (board.physical_context, "SystemBoard"),
      (board.binary_data_uri, source),
    ] {
    let (field, expected) = pair
    assert_eq(field.value(), Some(expected))
  }
  assert_eq(board.replaceable.value(), Some(true))
  assert_eq(backplane.replaceable.value(), Some(false))
  assert_true(backplane.serial_number is Null && backplane.sku is Missing)
  assert_true(board.json is { "Location": Object(_), .. })
  guard board.status is Value(board_status) &&
    backplane.status is Value(backplane_status) else {
    fail("expected reported part health")
  }
  assert_eq([board_status.health.value(), backplane_status.health.value()], [
    Some("OK"),
    Some("Warning"),
  ])
  assert_eq(client.get_assembly(assembly).resource.uri, assembly)
  assert_eq(reads, [chassis, assembly, assembly])
}

///|
async test "assembly preserves absent, null and expanded empty records before a linked read" {
  let chassis = "/redfish/v1/Chassis/rack"
  let assembly = chassis + "/Parts/catalog"
  let client = Client::from_inventory(Map([]))
  assert_true(
    parse_resource(chassis, {}).chassis_info().assembly(client) is Missing,
  )
  assert_true(
    parse_resource(chassis, { "Assembly": null })
    .chassis_info()
    .assembly(client)
    is Null,
  )
  let inline = parse_resource(chassis, {
    "Assembly": {
      "@odata.id": Json::string(assembly),
      "Id": "catalog",
      "Assemblies": [],
      "Assemblies@odata.count": 0,
    },
  }).chassis_info()
  guard inline.assembly(client) is Value(result) else {
    fail("expected to use inline once")
  }
  assert_true(result.members is Value([]))
  assert_eq(result.reported_count.value(), Some(0))
  try inline.assembly(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected explicit linked resource failure")
  }
}

///|
test "assembly rejects malformed part fields, count and array entries" {
  let path = "/redfish/v1/Chassis/rack/Assembly"
  for
    body in [
      ({ "Assemblies": {} } : Json),
      { "Assemblies": [null] },
      { "Assemblies": [{ "Replaceable": 1 }] },
      { "Assemblies": [{ "ReadyToRemove": 0 }] },
      { "Assemblies@odata.count": -1 },
    ] {
    try parse_resource(path, body).assembly() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed assembly data to fail")
    }
  }
}

///|
test "reported assembly readiness and replaceability preserve missing, null, false and true" {
  let uri = "/redfish/v1/Chassis/rack/Parts/catalog"
  let catalog = parse_resource(uri, {
    "Assemblies": [
      { "MemberId": "0" },
      { "MemberId": "1", "Replaceable": null, "ReadyToRemove": null },
      { "MemberId": "2", "Replaceable": false, "ReadyToRemove": false },
      { "MemberId": "3", "Replaceable": true, "ReadyToRemove": true },
      { "MemberId": "4", "Replaceable": false, "ReadyToRemove": true },
    ],
  }).assembly()
  guard catalog.members is Value([omitted, nullable, negative, positive, mixed]) else {
    fail("expected distinct reported part flags")
  }
  assert_true(
    omitted.replaceable is Missing && omitted.ready_to_remove is Missing,
  )
  assert_true(nullable.replaceable is Null && nullable.ready_to_remove is Null)
  assert_true(
    negative.replaceable is Value(false) &&
    negative.ready_to_remove is Value(false),
  )
  assert_true(
    positive.replaceable is Value(true) &&
    positive.ready_to_remove is Value(true),
  )
  assert_true(
    mixed.replaceable is Value(false) && mixed.ready_to_remove is Value(true),
  )
}
