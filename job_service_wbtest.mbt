///|
async test "the service root job summary retains its own time and policy without executing jobs" {
  let root = "/redfish/v1/"
  let job = root + "JobService"
  let jobs = job + "/History/current"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "JobService": link(job), "Tasks": link(root + "TaskService") }),
      (
        job,
        {
          "Id": "job",
          "DateTime": "2026-01-06T10:01:02+08:00",
          "ServiceEnabled": false,
          "ValidationPolicy": "Manual",
          "Status": { "State": "Disabled", "Health": "Warning" },
          "Jobs": link(jobs),
          "JobDocuments": link(job + "/Documents"),
          "JobExecutors": link(job + "/Executors"),
          "Log": link(job + "/Log"),
          "Actions": {
            "#JobService.CancelAllJobs": {
              "target": "/redfish/v1/JobService/Actions/ignored",
            },
          },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  guard client.job_service(client.service_root()) is Value(result) &&
    result.status is Value(health) else {
    fail("expected only the advertised job service")
  }
  assert_eq(result.resource.uri, job)
  assert_eq(result.date_time.value(), Some("2026-01-06T10:01:02+08:00"))
  assert_eq(result.service_enabled.value(), Some(false))
  assert_eq(result.validation_policy.value(), Some("Manual"))
  assert_eq(result.jobs_uri.value(), Some(jobs))
  assert_eq(health.state.value(), Some("Disabled"))
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(reads, [root, job])
  assert_eq(client.get_job_service(job).resource.uri, job)
  assert_eq(reads, [root, job, job])
}

///|
async test "job service metadata preserves missing null and unknown policy independently" {
  let root = "/redfish/v1/"
  let job = root + "JobService"
  let snapshot = Client::from_inventory(
    Map([(job, { "Id": "job", "ServiceEnabled": true })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(
    client.job_service(
      parse_resource(root, {
        "Tasks": { "@odata.id": "/redfish/v1/TaskService" },
      }),
    )
    is Missing,
  )
  assert_true(
    client.job_service(parse_resource(root, { "JobService": null })) is Null,
  )
  let expanded = parse_resource(root, {
    "JobService": {
      "@odata.id": Json::string(job),
      "Id": "job",
      "ServiceEnabled": null,
      "ValidationPolicy": "FuturePolicy",
      "DateTime": null,
    },
  })
  guard client.job_service(expanded) is Value(inline) else {
    fail("expected the local job service summary")
  }
  assert_true(
    inline.service_enabled is Null &&
    inline.date_time is Null &&
    inline.jobs_uri is Missing,
  )
  assert_eq(inline.validation_policy.value(), Some("FuturePolicy"))
  assert_eq(reads, [])
  guard client.job_service(expanded) is Value(fresh) else {
    fail("expected the explicitly linked service on refresh")
  }
  assert_eq(fresh.service_enabled.value(), Some(true))
  assert_true(fresh.validation_policy is Missing)
  assert_eq(reads, [job])
}

///|
test "job service parser does not coerce time policy or collection link types" {
  let path = "/redfish/v1/JobService"
  for
    json in [
      ({ "DateTime": 0 } : Json),
      { "ValidationPolicy": false },
      { "Jobs": "/redfish/v1/JobService/Jobs" },
    ] {
    try parse_resource(path, json).job_service() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed job service data to fail")
    }
  }
}
