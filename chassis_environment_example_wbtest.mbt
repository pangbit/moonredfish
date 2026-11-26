///|
fn[T : Show] environment_field_text(field : Field[T]) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(value) => value.to_string()
  }
}

///|
async fn print_chassis_environment(client : Client) -> Unit {
  for resource in client.chassis() {
    let chassis = resource.chassis_info()
    println("Chassis \{resource.uri}")
    if chassis.status is Value(status) {
      println(
        "  health=\{environment_field_text(status.health)} rollup=\{environment_field_text(status.health_rollup)}",
      )
    }
    let sensors = chassis.sensors(client)
    for sensor in sensors.items.value().unwrap_or([]) {
      let kind = environment_field_text(sensor.reading_type)
      let value = environment_field_text(sensor.reading)
      let unit = environment_field_text(sensor.reading_units)
      let health = match sensor.status {
        Value(status) => environment_field_text(status.health)
        Missing => "not reported"
        Null => "null"
      }
      println(
        "  \{sensor.resource.uri} type=\{kind} reading=\{value} unit=\{unit} health=\{health}",
      )
    }
    if sensors.collection_error() is Some(error) {
      println("  sensors \{error.to_string()}")
    }
  }
}

///|
async test "show the environmental sensors reported by an advertised chassis" {
  print_chassis_environment(chassis_sensor_fixture([], exhaust_missing=true))
}

///|
test "chassis thermal characteristics keep each saved field independent" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let saved = parse_resource(uri, {
    "EnvironmentalClass": "A3", "ThermalDirection": "FrontToBack",
    "ThermalManagedByParent": false,
    "Links": { "ContainedBy": { "@odata.id": "/redfish/v1/Chassis/rack" } },
  }).chassis_info().thermal_profile()
  assert_true(saved.environmental_class is Value("A3"))
  assert_true(saved.thermal_direction is Value("FrontToBack"))
  assert_true(saved.thermal_managed_by_parent is Value(false))

  let unknown = parse_resource(uri, {
    "EnvironmentalClass": "FutureClass", "ThermalDirection": "FuturePath",
    "ThermalManagedByParent": true,
  }).chassis_info().thermal_profile()
  assert_true(unknown.environmental_class is Value("FutureClass"))
  assert_true(unknown.thermal_direction is Value("FuturePath"))
  assert_true(unknown.thermal_managed_by_parent is Value(true))

  let absent = parse_resource(uri, {
    "Status": { "Health": "OK" },
    "Links": { "ContainedBy": { "@odata.id": "/redfish/v1/Chassis/rack" } },
  }).chassis_info().thermal_profile()
  assert_true(absent.environmental_class is Missing && absent.thermal_direction is Missing)
  assert_true(absent.thermal_managed_by_parent is Missing)
  let partial = parse_resource(uri, {
    "EnvironmentalClass": null, "ThermalManagedByParent": null,
  }).chassis_info().thermal_profile()
  assert_true(partial.environmental_class is Null && partial.thermal_direction is Missing)
  assert_true(partial.thermal_managed_by_parent is Null)
}
