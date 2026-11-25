///|
async test "NVMe queue counts and the reported zero-based size are not converted or merged" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "NVMeControllerProperties": {
            "ControllerType": "IO",
            "NVMeVersion": "2.0c",
            "AllocatedSubmissionQueues": 8,
            "AllocatedCompletionQueues": 0,
            "MaxQueueSize": 63,
          },
          "Links": { "Volumes": [{ "@odata.id": uri + "/unrequested-attachment" }] },
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let controller = client.get(uri).storage_controller()
  guard controller.nvme_queue_info() is Value(info) else {
    fail("expected the controller's NVMe queue metadata")
  }
  assert_eq(info.controller_type.value(), Some("IO"))
  assert_eq(info.nvme_version.value(), Some("2.0c"))
  assert_eq(info.allocated_submission_queues.value(), Some(8L))
  assert_eq(info.allocated_completion_queues.value(), Some(0L))
  assert_eq(info.max_queue_size.value(), Some(63L))
  assert_eq(seen, [uri])
}

///|
test "protocol capability and similarly named top-level fields do not supply an NVMe report" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let missing = parse_resource(uri, {
    "SupportedControllerProtocols": ["PCIe"],
    "MaxQueueSize": 255,
  }).storage_controller()
  let unset = parse_resource(uri, { "NVMeControllerProperties": null }).storage_controller()
  let partial = parse_resource(uri, {
    "NVMeControllerProperties": {
      "ControllerType": "VendorController",
      "AllocatedSubmissionQueues": null,
      "MaxQueueSize": null,
    },
  }).storage_controller()
  assert_true(missing.nvme_queue_info() is Missing)
  assert_true(unset.nvme_queue_info() is Null)
  guard partial.nvme_queue_info() is Value(info) else {
    fail("expected the supplied partial NVMe report")
  }
  assert_eq(info.controller_type.value(), Some("VendorController"))
  assert_true(info.nvme_version is Missing && info.allocated_submission_queues is Null)
  assert_true(info.allocated_completion_queues is Missing && info.max_queue_size is Null)
}
