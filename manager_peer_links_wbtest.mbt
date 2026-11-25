///|
async test "manager managed and managing peer arrays remain separate direct links" {
  let manager = "/redfish/v1/Managers/demo"
  let child = "/redfish/v1/Managers/child"
  let absent = "/redfish/v1/Managers/unavailable"
  let another = "/redfish/v1/Managers/another"
  let supervisor = "/redfish/v1/Managers/supervisor"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        manager,
        {
          "Links": {
            "ManagerForManagers": [link(child), link(absent), link(another)],
            "ManagedBy": [link(supervisor)],
            "ManagerForServers": [link("/redfish/v1/Systems/unrequested")],
          },
        },
      ),
      (
        child,
        {
          "Id": "child",
          "ManagerType": "BMC",
          "Links": { "ManagedBy": [link(manager)] },
          "ManagerDiagnosticData": link(child + "/Diagnostics"),
        },
      ),
      (another, { "Id": "another" }),
      (
        supervisor,
        {
          "Id": "supervisor",
          "Status": { "Health": "Warning" },
          "Links": { "ManagerForManagers": [link(manager)] },
        },
      ),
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
  let owner = client.get(manager).manager_info()
  assert_eq(
    owner.managed_manager_uris().value(),
    Some([child, absent, another]),
  )
  assert_eq(owner.managing_manager_uris().value(), Some([supervisor]))
  assert_eq(seen, [manager])
  let managed = owner.managed_managers(client)
  guard managed.items is Value([a, b]) else {
    fail("expected two readable managed peers")
  }
  assert_eq([a.resource.uri, b.resource.uri], [child, another])
  assert_eq(a.manager_type.value(), Some("BMC"))
  assert_true(b.managing_manager_uris() is Missing)
  assert_eq(managed.failures.length(), 1)
  assert_true(managed.failures.get(absent) is Some(HttpStatus(404)))
  assert_eq(seen, [manager, child, absent, another])
  let managing = owner.managing_managers(client)
  guard managing.items is Value([s]) else {
    fail("expected the separately declared managing peer")
  }
  assert_eq(s.resource.uri, supervisor)
  assert_eq(s.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(managing.failures.is_empty())
  assert_eq(seen, [manager, child, absent, another, supervisor])
}

///|
async test "absent manager arrays are not inferred from another management role" {
  let manager = "/redfish/v1/Managers/demo"
  let owner = parse_resource(manager, {
    "ManagerForManagers": [{ "@odata.id": "/redfish/v1/Managers/other" }],
    "Links": {
      "ManagedBy": null,
      "ManagerForServers": [{ "@odata.id": "/redfish/v1/Systems/node" }],
    },
  }).manager_info()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.managed_manager_uris() is Missing)
  assert_true(owner.managing_manager_uris() is Null)
  assert_true(owner.managed_managers(client).items is Null)
  assert_true(owner.managing_managers(client).items is Null)
  assert_eq(seen, [])
}
