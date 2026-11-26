///|
async test "an advertised version collection retains readable members around a 404 across pages" {
  let service = "/redfish/v1/UpdateService"
  let firmware = service + "/FirmwareInventory"
  let software = service + "/SoftwareInventory"
  let controller = "/redfish/v1/Systems/node/Storage/array/Controllers/primary"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  for path in [firmware, software] {
    let next = path + "?$skip=2"
    let first = path + "/B"
    let missing = path + "/unavailable"
    let last = path + "/A"
    let snapshot = Client::from_inventory(
      Map([
        (DefaultServiceRoot, { "UpdateService": link(service) }),
        (
          service,
          {
            "FirmwareInventory": link(firmware),
            "SoftwareInventory": link(software),
          },
        ),
        (
          path,
          {
            "Members": [link(first), link(missing)],
            "Members@odata.nextLink": Json::string(next),
          },
        ),
        (next, { "Members": [link(last)] }),
        (
          first,
          {
            "Id": "B",
            "Version": "2.8",
            "Status": { "State": "Enabled", "Health": "OK" },
            "RelatedItem": [link(controller)],
          },
        ),
        (
          last,
          {
            "Id": "A",
            "Version": "1.4",
            "Status": { "State": "StandbyOffline" },
            "RelatedItem": [],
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
    guard client.update_service(client.service_root()) is Value(update) else {
      fail("expected UpdateService")
    }
    let found = if path == firmware {
      client.list_firmware_inventory(update)
    } else {
      client.list_software_inventory(update)
    }
    guard found.items is Value([a, b]) else {
      fail("expected two readable versions")
    }
    assert_eq(found.failures.length(), 1)
    assert_true(found.failures.get(missing) is Some(HttpStatus(404)))
    assert_eq(a.resource.uri, first)
    assert_eq(b.resource.uri, last)
    assert_eq(a.version.value(), Some("2.8"))
    assert_eq(b.version.value(), Some("1.4"))
    guard a.status is Value(active) && b.status is Value(standby) else {
      fail("expected status")
    }
    assert_eq(active.state.value(), Some("Enabled"))
    assert_eq(active.health.value(), Some("OK"))
    assert_eq(standby.state.value(), Some("StandbyOffline"))
    assert_true(standby.health is Missing)
    assert_eq(a.related_item_links().value(), Some([controller]))
    assert_true(b.related_item_links() is Value([]))
    assert_eq(reads, [
      DefaultServiceRoot,
      service,
      path,
      next,
      first,
      missing,
      last,
    ])
    if path == firmware {
      try client.firmware_inventory(update) catch {
        HttpStatus(404) => ()
        error => raise error
      } noraise {
        _ => fail("strict firmware inventory should raise the member error")
      }
    }
  }
}

///|
async test "unreported inventory links make no requests and an advertised empty collection is read" {
  let service = "/redfish/v1/UpdateService"
  let software = service + "/SoftwareInventory"
  let snapshot = Client::from_inventory(Map([(software, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  assert_true(
    client.update_service(parse_resource(DefaultServiceRoot, {})) is Missing,
  )
  let empty = parse_resource(service, { "SoftwareInventory": null })
  let f = client.list_firmware_inventory(empty)
  let s = client.list_software_inventory(empty)
  assert_true(
    f.items is Null &&
    s.items is Null &&
    f.failures.is_empty() &&
    s.failures.is_empty(),
  )
  assert_true(reads.is_empty())
  let declared = parse_resource(service, {
    "SoftwareInventory": { "@odata.id": Json::string(software) },
  })
  let result = client.list_software_inventory(declared)
  assert_true(result.items is Null && result.failures.is_empty())
  assert_eq(reads, [software])
}

///|
test "firmware size, write protection and reset requirement keep independent presence" {
  let uri = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let parse = fn(body : Json) -> SoftwareInventory raise RedfishError {
    parse_resource(uri, body).software_inventory()
  }
  let absent = parse({ "Updateable": true, "Staged": true, "Active": false })
  assert_true(
    absent.size_bytes() is Missing &&
    absent.write_protected() is Missing &&
    absent.reset_required_on_update() is Missing,
  )
  let unset = parse({
    "SizeBytes": null,
    "WriteProtected": null,
    "ResetRequiredOnUpdate": null,
  })
  assert_true(
    unset.size_bytes() is Null &&
    unset.write_protected() is Null &&
    unset.reset_required_on_update() is Null,
  )
  let a = parse({
    "SizeBytes": 67108864,
    "WriteProtected": true,
    "ResetRequiredOnUpdate": false,
  })
  assert_true(
    a.size_bytes() is Value(67108864L) &&
    a.write_protected() is Value(true) &&
    a.reset_required_on_update() is Value(false),
  )
  let b = parse({
    "SizeBytes": 0,
    "WriteProtected": false,
    "ResetRequiredOnUpdate": true,
  })
  assert_true(
    b.size_bytes() is Value(0L) &&
    b.write_protected() is Value(false) &&
    b.reset_required_on_update() is Value(true),
  )
}

///|
test "firmware size preserves exact archived integers" {
  let uri = "/redfish/v1/UpdateService/FirmwareInventory/A"
  for
    (wire, expected) in [
      ("9007199254740993", 9007199254740993L),
      ("9223372036854775807", 9223372036854775807L),
    ] {
    let body = @json.parse(
      "{\"SizeBytes\":" + wire + "}",
      preserve_number_repr=true,
    )
    assert_eq(
      parse_resource(uri, body).software_inventory().size_bytes().value(),
      Some(expected),
    )
  }
  for
    value in [
      @json.parse("9223372036854775808", preserve_number_repr=true),
      Json::number(1.5),
      Json::string("42"),
      Json::number(9007199254740992.0),
    ] {
    let image = parse_resource(uri, {
      "SizeBytes": value,
      "WriteProtected": true,
    }).software_inventory()
    assert_true(image.write_protected() is Value(true))
    try image.size_bytes() catch {
      InvalidResponse(_) => ()
      e => raise e
    } noraise {
      _ => fail("expected an exact signed 64-bit size")
    }
  }
}

///|
test "additional versions preserve presence and keep component strings separate from Version" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let parse = fn(body : Json) -> SoftwareInventory raise RedfishError {
    parse_resource(path, body).software_inventory()
  }
  let absent = parse({ "Version": "2.8" })
  assert_true(
    absent.version is Value("2.8") && absent.additional_versions() is Missing,
  )
  assert_true(
    parse({ "AdditionalVersions": null }).additional_versions() is Null,
  )
  guard parse({ "AdditionalVersions": {} }).additional_versions()
    is Value(empty) else {
    fail("expected a reported empty object")
  }
  assert_true(
    empty.boot_parameters is Missing &&
    empty.bootloader is Missing &&
    empty.factory_configuration is Missing &&
    empty.kernel is Missing &&
    empty.microcode is Missing &&
    empty.os_distribution is Missing &&
    empty.oem is Missing,
  )
  let components = parse({
    "AdditionalVersions": {
      "Bootloader": "",
      "Kernel": null,
      "Microcode": "0007",
      "Oem": { "Example": { "Build": 17 } },
    },
  })
  guard components.additional_versions() is Value(parts) else {
    fail("expected reported component versions")
  }
  assert_true(
    components.version is Missing &&
    parts.bootloader is Value("") &&
    parts.kernel is Null &&
    parts.microcode is Value("0007"),
  )
  assert_eq(parts.oem.value(), Some(({ "Example": { "Build": 17 } } : Json)))
}

///|
test "reading additional versions enforces the reported field types" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/A"
  for raw in (["2.8", { "Microcode": 7 }] : Array[Json]) {
    let image = parse_resource(path, {
      "Version": "2.8",
      "AdditionalVersions": raw,
    }).software_inventory()
    assert_true(image.version is Value("2.8"))
    try image.additional_versions() catch {
      InvalidResponse(_) => ()
      e => raise e
    } noraise {
      _ => fail("expected invalid additional version data")
    }
  }
}

///|
test "firmware release date and type preserve exactly what each entry reported" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let parse = fn(body : Json) -> SoftwareInventory raise RedfishError {
    parse_resource(path, body).software_inventory()
  }
  let prototype = parse({
    "Version": "2.8",
    "Active": true,
    "ReleaseDate": "2024-03-11T16:20:30.125+05:30",
    "ReleaseType": "Prototype",
  })
  assert_true(
    prototype.release_date() is Value("2024-03-11T16:20:30.125+05:30") &&
    prototype.release_type() is Value("Prototype"),
  )
  let absent = parse({
    "Version": "2024.03.10",
    "Active": true,
    "Staged": false,
    "Status": { "State": "Enabled" },
  })
  assert_true(
    absent.release_date() is Missing && absent.release_type() is Missing,
  )
  let other = parse({ "ReleaseDate": null, "ReleaseType": "Other" })
  assert_true(
    other.release_date() is Null && other.release_type() is Value("Other"),
  )
  let empty = parse({ "ReleaseDate": "", "ReleaseType": null })
  assert_true(empty.release_date() is Value("") && empty.release_type() is Null)
  assert_true(parse({ "ReleaseType": "" }).release_type() is Value(""))
  assert_true(
    parse({ "ReleaseType": "VendorPreview" }).release_type()
    is Value("VendorPreview"),
  )
}

///|
test "firmware state and scheme preserve the service declarations" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/"
  let a = parse_resource(path + "A", {
    "Name": "Platform firmware",
    "Version": "2.8",
    "Active": true,
    "Staged": false,
    "VersionScheme": "DotIntegerNotation",
  }).software_inventory()
  let b = parse_resource(path + "B", {
    "Name": "Platform firmware",
    "Version": "2.8",
    "Active": false,
    "Staged": true,
    "VersionScheme": "OEM",
  }).software_inventory()
  assert_true(
    a.active() is Value(true) &&
    a.staged() is Value(false) &&
    a.version_scheme() is Value("DotIntegerNotation"),
  )
  assert_true(
    b.active() is Value(false) &&
    b.staged() is Value(true) &&
    b.version_scheme() is Value("OEM"),
  )
  let both = parse_resource(path + "C", {
    "Active": true,
    "Staged": true,
    "VersionScheme": "VendorFormat",
  }).software_inventory()
  assert_true(
    both.active() is Value(true) &&
    both.staged() is Value(true) &&
    both.version_scheme() is Value("VendorFormat"),
  )
}

///|
test "version text, enabled status and target links do not establish firmware state" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let missing = parse_resource(path, {
    "Version": "1.2.3",
    "Status": { "State": "Enabled" },
    "Updateable": true,
    "Links": {
      "ActiveTargets": [{ "@odata.id": "/redfish/v1/Managers/bmc" }],
      "StagedTargets": [{ "@odata.id": "/redfish/v1/Managers/standby" }],
    },
  }).software_inventory()
  assert_true(
    missing.active() is Missing &&
    missing.staged() is Missing &&
    missing.version_scheme() is Missing,
  )
  let partial = parse_resource(path, {
    "Active": false,
    "Staged": null,
    "VersionScheme": "",
  }).software_inventory()
  assert_true(
    partial.active() is Value(false) &&
    partial.staged() is Null &&
    partial.version_scheme() is Value(""),
  )
  let unset = parse_resource(path, { "Active": null, "VersionScheme": null }).software_inventory()
  assert_true(
    unset.active() is Null &&
    unset.staged() is Missing &&
    unset.version_scheme() is Null,
  )
}

///|
async test "reading version associations preserves duplicate links and makes no implicit reads" {
  let item = "/redfish/v1/UpdateService/FirmwareInventory/A"
  let drive = "/redfish/v1/Drives/B"
  let missing = "/redfish/v1/Drives/unreported"
  let port = "/redfish/v1/Fabrics/io/Switches/S1/Ports/2"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let resources : Map[String, Json] = Map([
    (
      drive,
      { "Id": "B", "Links": { "Volumes": [link("/redfish/v1/Storage/extra")] } },
    ),
    (port, { "Id": "2" }),
  ])
  let base = Client::from_inventory(resources)
  let reads = []
  let client = {
    ..base,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (base.resource_get)(c, uri, headers, budget)
    },
  }
  for
    body in ([{}, { "RelatedItem": null }, { "RelatedItem": [] }] : Array[Json]) {
    let found = parse_resource(item, body)
      .software_inventory()
      .related_item(client)
    assert_true(found.items is Null && found.failures.is_empty())
  }
  assert_true(reads.is_empty())
  let image = parse_resource(item, {
    "RelatedItem": [link(drive), link(missing), link(port), link(drive)],
  }).software_inventory()
  let found = image.related_item(client)
  guard found.items is Value(items) else {
    fail("expected readable components")
  }
  assert_eq(items.map(r => r.uri), [drive, port, drive])
  assert_true(
    found.failures.length() == 1 &&
    found.failures.get(missing) is Some(HttpStatus(404)),
  )
  assert_eq(reads, [drive, missing, port, drive])
}

///|
test "version associations preserve absent null and reported link order" {
  let path = "/redfish/v1/UpdateService/FirmwareInventory/B"
  assert_true(
    parse_resource(path, {}).software_inventory().related_item_links()
    is Missing,
  )
  assert_true(
    parse_resource(path, { "RelatedItem": null })
    .software_inventory()
    .related_item_links()
    is Null,
  )
  let item = parse_resource(path, {
    "RelatedItem": [
      { "@odata.id": "/redfish/v1/Chassis/B" },
      { "@odata.id": "/redfish/v1/Chassis/A" },
    ],
  }).software_inventory()
  assert_eq(
    item.related_item_links().value(),
    Some(["/redfish/v1/Chassis/B", "/redfish/v1/Chassis/A"]),
  )
}
