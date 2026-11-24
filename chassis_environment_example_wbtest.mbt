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
