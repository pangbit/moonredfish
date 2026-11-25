///|
async test "existing job progress and status stay independent of tasks and action metadata" {
  let root = "/redfish/v1/"
  let service = root + "JobService"
  let jobs = service + "/History/current"
  let next = jobs + "?$skiptoken=second"
  let first = jobs + "/B"
  let missing = jobs + "/unavailable"
  let last = jobs + "/A"
  let unknown = jobs + "/C"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        root,
        { "JobService": link(service), "Tasks": link(root + "TaskService") },
      ),
      (service, { "Jobs": link(jobs) }),
      (
        jobs,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last), link(unknown)] }),
      (
        first,
        {
          "Id": "B",
          "JobState": "Running",
          "JobStatus": "Warning",
          "PercentComplete": 0,
          "StartTime": "2026-01-06T10:00:00Z",
          "Steps": link(first + "/Steps"),
          "Links": { "Executor": link("/redfish/v1/JobService/Executors/demo") },
          "Parameters": { "example": "synthetic-not-for-output" },
          "Messages": [{ "Message": "synthetic-message-not-for-output" }],
          "Actions": {
            "#Job.Cancel": {
              "target": "/redfish/v1/JobService/Actions/ignored",
            },
          },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "JobState": "Completed",
          "JobStatus": "OK",
          "PercentComplete": null,
          "StartTime": "2026-01-06T09:00:00Z",
          "EndTime": "2026-01-06T09:05:00Z",
        },
      ),
      (
        unknown,
        {
          "Id": "C",
          "JobState": "VendorWaiting",
          "JobStatus": null,
          "TaskState": "Completed",
          "TaskStatus": "Critical",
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
  guard client.job_service(client.service_root()) is Value(owner) else {
    fail("expected advertised job service")
  }
  assert_eq(reads, [root, service])
  let inventory = owner.jobs(client)
  guard inventory.items is Value([b, a, c]) else {
    fail("expected all readable jobs in service order")
  }
  assert_eq([b.resource.uri, a.resource.uri, c.resource.uri], [
    first, last, unknown,
  ])
  assert_eq([b.resource.id, a.resource.id, c.resource.id], [
    Some("B"),
    Some("A"),
    Some("C"),
  ])
  assert_eq(b.job_state.value(), Some("Running"))
  assert_eq(b.job_status.value(), Some("Warning"))
  assert_eq(b.percent_complete.value(), Some(0))
  assert_eq(b.start_time.value(), Some("2026-01-06T10:00:00Z"))
  assert_true(b.end_time is Missing)
  assert_eq(a.job_state.value(), Some("Completed"))
  assert_eq(a.job_status.value(), Some("OK"))
  assert_true(a.percent_complete is Null)
  assert_eq(a.end_time.value(), Some("2026-01-06T09:05:00Z"))
  assert_eq(c.job_state.value(), Some("VendorWaiting"))
  assert_true(c.job_status is Null && c.percent_complete is Missing)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [root, service, jobs, next, first, missing, last, unknown])
  assert_eq(client.get_job(last).resource.uri, last)
}

///|
async test "absent and null Jobs declarations do not fall back to another collection" {
  let service = "/redfish/v1/JobService"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  for payload in [({} : Json), { "Jobs": null }] {
    let inventory = parse_resource(service, payload).job_service().jobs(client)
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "job progress retains the reported integer without clamping or deriving state" {
  let path = "/redfish/v1/JobService/History/current/A"
  for percent in [100, 101] {
    let waiting = parse_resource(path, {
      "PercentComplete": @json.to_json(percent),
    }).job()
    assert_eq(waiting.percent_complete.value(), Some(percent))
    assert_true(waiting.job_state is Missing)
  }
  for value in [@json.to_json(-1), @json.to_json(1.25)] {
    try parse_resource(path, { "PercentComplete": value }).job() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected an invalid completion percentage")
    }
  }
}
