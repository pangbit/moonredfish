///|
async test "storage service default class is independent of its catalog and resolves inline once" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let catalog = service + "/Policy/options"
  let cursor = catalog + "?cursor=next"
  let first = catalog + "/other"
  let missing = catalog + "/unavailable"
  let default = catalog + "/current"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        service,
        {
          "ClassesOfService": link(catalog),
          "DefaultClassOfService": {
            "@odata.id": Json::string(default),
            "Id": "current",
            "ClassOfServiceVersion": "01.01.000",
          },
          "Links": { "DefaultClassOfService": link(service + "/Deprecated") },
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(default)] }),
      (
        first,
        {
          "Id": "other",
          "ClassOfServiceVersion": "09.0.0",
          "DataSecurityLinesOfService": [link(first + "/unrequested")],
        },
      ),
      (default, { "Id": "current", "ClassOfServiceVersion": "01.02.000" }),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get_storage_service(service)
  assert_eq(owner.classes_of_service_uri().value(), Some(catalog))
  assert_eq(seen, [service])
  guard owner.default_class_of_service(client) is Value(inline_class) else {
    fail("expected expanded default metadata")
  }
  assert_eq(inline_class.resource.uri, default)
  assert_eq(inline_class.version.value(), Some("01.01.000"))
  assert_eq(seen, [service])
  let classes = owner.classes_of_service(client)
  guard classes.items is Value([a, b]) else {
    fail("expected the catalog's readable classes")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, default])
  assert_eq(a.version.value(), Some("09.0.0"))
  assert_eq(b.version.value(), Some("01.02.000"))
  assert_eq(classes.failures.length(), 1)
  assert_true(classes.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [service, catalog, cursor, first, missing, default])
  guard owner.default_class_of_service(client) is Value(next) else {
    fail("expected a later explicit default read at the declared URI")
  }
  assert_eq(next.resource.uri, default)
  assert_eq(next.version.value(), Some("01.02.000"))
  assert_eq(seen, [service, catalog, cursor, first, missing, default, default])
}

///|
async test "missing and null default class never uses a deprecated link or catalog member" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let catalog = { "@odata.id": service + "/Policy/options" }
  let deprecated = { "@odata.id": service + "/Policy/old-default" }
  let no_default = parse_resource(service, {
    "ClassesOfService": catalog,
    "Links": { "DefaultClassOfService": deprecated },
  }).storage_service()
  let unset = parse_resource(service, {
    "DefaultClassOfService": null,
    "Links": {
      "DefaultClassOfService": deprecated,
      "ClassesOfService": catalog,
    },
  }).storage_service()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(no_default.default_class_of_service(client) is Missing)
  assert_true(unset.default_class_of_service(client) is Null)
  assert_true(unset.classes_of_service_uri() is Missing)
  assert_true(unset.classes_of_service(client).items is Null)
  assert_eq(seen, [])
}
