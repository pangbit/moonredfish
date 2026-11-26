///|
async test "a storage group's parent and child reads each stop after the declared members" {
  let base = "/redfish/v1/Storage/array/AccessSets/"
  let link = fn(id : String) -> Json {
    { "@odata.id": Json::string(base + id) }
  }
  let saved = Client::from_inventory(
    Map([
      (
        base + "B",
        {
          "Links": {
            "ChildStorageGroups": [
              link("9"),
              link("child-unavailable"),
              link("2"),
            ],
            "ParentStorageGroups": [
              link("7"),
              link("parent-unavailable"),
              link("1"),
            ],
          },
        },
      ),
      (
        base + "9",
        { "Id": "9", "Links": { "ParentStorageGroups": [link("B")] } },
      ),
      (base + "2", { "Id": "2" }),
      (
        base + "7",
        { "Id": "7", "Links": { "ChildStorageGroups": [link("B")] } },
      ),
      (base + "1", { "Id": "1" }),
    ]),
  )
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (saved.resource_get)(c, uri, headers, budget)
    },
  }
  let group = client.get(base + "B").storage_group()
  let children = group.child_storage_groups(client)
  guard children.items is Value([first, second]) else {
    fail("expected two children")
  }
  assert_eq([first.resource.id, second.resource.id], [Some("9"), Some("2")])
  assert_eq(children.failures.length(), 1)
  assert_true(
    children.failures.get(base + "child-unavailable") is Some(HttpStatus(404)),
  )
  assert_eq(reads, [
    base + "B",
    base + "9",
    base + "child-unavailable",
    base + "2",
  ])
  reads.clear()
  let parents = group.parent_storage_groups(client)
  guard parents.items is Value([first, last]) else {
    fail("expected two parents")
  }
  assert_eq([first.resource.id, last.resource.id], [Some("7"), Some("1")])
  assert_eq(parents.failures.length(), 1)
  assert_true(
    parents.failures.get(base + "parent-unavailable") is Some(HttpStatus(404)),
  )
  assert_eq(reads, [base + "7", base + "parent-unavailable", base + "1"])
  reads.clear()
  let reverse = second.parent_storage_groups(client)
  assert_true(reverse.items is Null && reverse.failures.is_empty())
  let reverse = last.child_storage_groups(client)
  assert_true(reverse.items is Null && reverse.failures.is_empty())
  assert_true(reads.is_empty())
}

///|
async test "null and empty storage group links produce no member reads" {
  let group = parse_resource("/redfish/v1/Storage/array/AccessSets/B", {
    "Links": { "ChildStorageGroups": null, "ParentStorageGroups": [] },
  }).storage_group()
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  for
    result in [
      group.child_storage_groups(client),
      group.parent_storage_groups(client),
    ] {
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(reads.is_empty())
}
