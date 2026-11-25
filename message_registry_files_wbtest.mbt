///|
async test "registry locators preserve version language and different locations without retrieving files" {
  let root = "/redfish/v1/"
  let registries = root + "Registries/catalog"
  let next = registries + "?$skiptoken=second"
  let base = registries + "/Base"
  let unavailable = registries + "/unavailable"
  let demo = registries + "/DemoOps"
  let local_uri = "/redfish/v1/RegistryFiles/Base.en.json"
  let external_uri = "https://registry.example.invalid/public/Base.en.json"
  let archive_uri = "/redfish/v1/RegistryFiles/Base-locales.zip"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "Registries": link(registries) }),
      (
        registries,
        {
          "Members": [link(base), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(demo)] }),
      (
        base,
        {
          "Id": "Base",
          "Registry": "Base.1.20",
          "Languages": ["en-US", "zh-Hans"],
          "Location": [
            {
              "Language": "en-US",
              "Uri": Json::string(local_uri),
              "PublicationUri": Json::string(external_uri),
            },
            {
              "Language": "zh-Hans",
              "ArchiveUri": Json::string(archive_uri),
              "ArchiveFile": "Base.zh-Hans.json",
            },
          ],
        },
      ),
      (
        demo,
        {
          "Id": "DemoOps",
          "Registry": "Acme.Operations.2.3",
          "Languages": [],
          "Location": null,
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let inventory = client.list_message_registry_files(client.service_root())
  guard inventory.items is Value([standard, vendor]) &&
    standard.locations is Value([file, archive]) else {
    fail("expected available registry metadata in collection order")
  }
  assert_eq([standard.resource.uri, vendor.resource.uri], [base, demo])
  assert_eq(standard.registry.value(), Some("Base.1.20"))
  assert_eq(standard.languages.value(), Some(["en-US", "zh-Hans"]))
  assert_eq(file.language.value(), Some("en-US"))
  assert_eq([file.uri.value(), file.publication_uri.value()], [
    Some(local_uri),
    Some(external_uri),
  ])
  assert_true(file.archive_uri is Missing && file.archive_file is Missing)
  assert_eq(archive.language.value(), Some("zh-Hans"))
  assert_eq(archive.archive_uri.value(), Some(archive_uri))
  assert_eq(archive.archive_file.value(), Some("Base.zh-Hans.json"))
  assert_true(archive.uri is Missing && archive.publication_uri is Missing)
  assert_eq(vendor.registry.value(), Some("Acme.Operations.2.3"))
  assert_true(vendor.languages is Value([]) && vendor.locations is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [root, registries, next, base, unavailable, demo])
  assert_eq(client.get_message_registry_file(demo).resource.uri, demo)
}

///|
async test "unadvertised registries do not cause a fallback lookup" {
  let root = "/redfish/v1/"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  for json in [({} : Json), { "Registries": null }] {
    let result = client.list_message_registry_files(parse_resource(root, json))
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "registry location parsing preserves unset metadata without normalization" {
  let path = "/redfish/v1/Registries/catalog/Demo"
  let registry = parse_resource(path, {
    "Registry": "Demo.02.03",
    "Location": [{ "Uri": null, "Language": "default" }],
  }).message_registry_file()
  guard registry.locations is Value([entry]) else {
    fail("expected the location markup")
  }
  assert_eq(registry.registry.value(), Some("Demo.02.03"))
  assert_true(
    registry.languages is Missing &&
    entry.uri is Null &&
    entry.archive_uri is Missing,
  )
  assert_eq(entry.language.value(), Some("default"))
}
