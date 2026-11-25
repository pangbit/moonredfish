///|
async test "pool service-class summaries follow only the declared catalog and pages" {
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let catalog = pool + "/Policy/options"
  let cursor = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let second = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        pool,
        {
          "ClassesOfService": link(catalog),
          "AllocatedPools": link(pool + "/allocated-unrequested"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(second)] }),
      (
        first,
        {
          "Id": "B",
          "Name": "Demo class B",
          "ClassOfServiceVersion": "01.02.003",
          "DataProtectionLinesOfService": [
            link(first + "/unrequested-protection"),
          ],
          "DataSecurityLinesOfService": [link(first + "/unrequested-security")],
        },
      ),
      (second, { "Id": "A", "ClassOfServiceVersion": null }),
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
  let owner = client.get(pool).storage_pool()
  assert_eq(owner.classes_of_service_uri().value(), Some(catalog))
  assert_eq(seen, [pool])
  let classes = owner.classes_of_service(client)
  guard classes.items is Value([a, b]) else {
    fail("expected two readable service classes")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.resource.name, Some("Demo class B"))
  assert_eq(a.version.value(), Some("01.02.003"))
  assert_true(b.version is Null)
  assert_eq(classes.failures.length(), 1)
  assert_true(classes.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [pool, catalog, cursor, first, missing, second])
  assert_eq(client.get_class_of_service(second).resource.uri, second)
  assert_eq(seen, [pool, catalog, cursor, first, missing, second, second])
}

///|
async test "pool service classes do not infer policies; an explicit known catalog is separate" {
  let catalog = "/redfish/v1/StorageServices/site/Policy/supplied"
  let uri = catalog + "/0"
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let absent = parse_resource(pool, {
    "Links": { "ClassesOfService": { "@odata.id": Json::string(catalog) } },
  }).storage_pool()
  let unset = parse_resource(pool, { "ClassesOfService": null }).storage_pool()
  let archive = Client::from_inventory(
    Map([
      (catalog, { "Members": [{ "@odata.id": Json::string(uri) }] }),
      (uri, { "Id": "0", "Version": "do-not-substitute" }),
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
  assert_true(absent.classes_of_service_uri() is Missing)
  assert_true(unset.classes_of_service_uri() is Null)
  assert_true(absent.classes_of_service(client).items is Null)
  assert_true(unset.classes_of_service(client).items is Null)
  assert_eq(seen, [])
  let supplied = client.list_referenced_classes_of_service(catalog)
  guard supplied.items is Value([summary]) else {
    fail("expected one directly supplied service class")
  }
  assert_eq(summary.resource.uri, uri)
  assert_true(summary.version is Missing)
  assert_eq(seen, [catalog, uri])
}
