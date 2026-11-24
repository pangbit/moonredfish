///|
async test "an unreported drive list cannot establish a membership change" {
  let shelf = "/redfish/v1/Systems/node/Storage/shelf"
  let disk = "/redfish/v1/Chassis/A/Drives/1"
  let known = snapshot(shelf, [disk], [(disk, "1")])
  let bodies : Array[Json] = [Json::empty_object(), { "Drives": null }]
  for body in bodies {
    let unknown = @moonredfish.Client::from_inventory(Map([(shelf, body)]))
    assert_eq(compare_drives(known, unknown, shelf), [
      "Later drive membership unavailable for " + shelf,
    ])
    assert_eq(compare_drives(unknown, known, shelf), [
      "Earlier drive membership unavailable for " + shelf,
    ])
  }
  let empty = snapshot(shelf, [], [(disk, "1")])
  assert_eq(compare_drives(known, empty, shelf), [
    disk + " | no longer declared | previously read, id=1 name=Data disk",
  ])
}

///|
async test "a declared disk becoming readable again is still the same member URI" {
  let shelf = "/redfish/v1/Systems/node/Storage/shelf"
  let disk = "/redfish/v1/Chassis/A/Drives/1"
  let before = snapshot(shelf, [disk], [])
  let after = snapshot(shelf, [disk], [(disk, "1")])
  assert_eq(compare_drives(before, after, shelf), [
    disk +
    " | still declared | previously HTTP 404 | now read, id=1 name=Data disk",
  ])
}
