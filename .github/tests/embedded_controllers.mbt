///|
fn main raise {
  let storage = @moonredfish.parse_resource("/redfish/v1/Storage/shelf", {
    "@odata.type": "#Storage.v1_12_0.Storage",
    "Id": "shelf",
    "StorageControllers": [
      { "MemberId": "007", "Model": "Shelf B", "FirmwareVersion": "02.01" },
      { "MemberId": "02", "Model": "Shelf A", "FirmwareVersion": "01.08" },
    ],
  }).storage()
  guard storage.embedded_controllers() is Value([Value(first), Value(second)]) else {
    fail("expected two embedded storage controllers")
  }
  assert_true(first.member_id is Value("007") && second.member_id is Value("02"))
  assert_true(first.model is Value("Shelf B") && second.model is Value("Shelf A"))
  assert_true(first.firmware_version is Value("02.01"))
  assert_true(second.firmware_version is Value("01.08"))
  println("Packaged SDK: both embedded controllers retained their IDs, models and firmware")
}
