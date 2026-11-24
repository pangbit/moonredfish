///|
test "settings models and apply-time constants match the reference" {
  let settings = @moonredfish.Settings::from_json({
    "ETag": "synthetic-etag",
    "Messages": [
      {
        "MessageId": "Synthetic.1.0",
        "Message": "synthetic message",
        "Severity": "OK",
      },
    ],
    "SettingsObject": { "@odata.id": "/redfish/v1/Systems/1/Settings" },
    "SupportedApplyTimes": [
      "Immediate", "OnReset", "AtMaintenanceWindowStart", "InMaintenanceWindowOnReset",
    ],
    "Time": "2026-01-01T00:00:00Z",
  })
  assert_eq(settings.etag.value(), Some("synthetic-etag"))
  assert_eq(
    settings.settings_object.value(),
    Some("/redfish/v1/Systems/1/Settings"),
  )
  assert_eq(settings.time.value(), Some("2026-01-01T00:00:00Z"))
  assert_eq(
    settings.supported_apply_times.value(),
    Some([
      "Immediate", "OnReset", "AtMaintenanceWindowStart", "InMaintenanceWindowOnReset",
    ]),
  )
  guard settings.messages is Value(messages) else { fail("expected message") }
  assert_eq(messages.length(), 1)
  assert_eq(messages[0].message_id.value(), Some("Synthetic.1.0"))
  assert_eq(messages[0].message.value(), Some("synthetic message"))
  assert_eq(messages[0].severity.value(), Some("OK"))
  let operation = @moonredfish.OperationApplyTimeSupport::from_json(
    @json.parse(
      "{\"MaintenanceWindowDurationInSeconds\":18446744073709551615,\"MaintenanceWindowStartTime\":\"2026-01-02T00:00:00Z\",\"SupportedValues\":[\"Immediate\",\"OnReset\",\"AtMaintenanceWindowStart\",\"InMaintenanceWindowOnReset\",\"OnStartUpdateRequest\",\"OnTargetReset\"]}",
      preserve_number_repr=true,
    ),
  )
  assert_eq(
    operation.maintenance_window_duration_in_seconds.value(),
    Some(18446744073709551615UL),
  )
  assert_eq(
    operation.maintenance_window_start_time.value(),
    Some("2026-01-02T00:00:00Z"),
  )
  assert_eq(
    operation.supported_values.value(),
    Some([
      "Immediate", "OnReset", "AtMaintenanceWindowStart", "InMaintenanceWindowOnReset",
      "OnStartUpdateRequest", "OnTargetReset",
    ]),
  )
  let window = @moonredfish.MaintenanceWindow::from_json({
    "MaintenanceWindowDurationInSeconds": 600,
    "MaintenanceWindowStartTime": "2026-01-01T00:00:00Z",
  })
  assert_eq(window.maintenance_window_duration_in_seconds.value(), Some(600UL))
  let preferred = @moonredfish.PreferredApplyTime::from_json({
    "ApplyTime": "AtMaintenanceWindowStart",
    "MaintenanceWindowDurationInSeconds": 60,
    "MaintenanceWindowStartTime": "2026-01-01T00:00:00Z",
  })
  assert_eq(preferred.apply_time.value(), Some("AtMaintenanceWindowStart"))
  assert_eq(
    preferred.maintenance_window_duration_in_seconds.value(),
    Some(60UL),
  )
  assert_eq(
    [
      @moonredfish.ImmediateSettingsApplyTime,
      @moonredfish.OnResetSettingsApplyTime,
      @moonredfish.AtMaintenanceWindowStartSettingsApplyTime,
      @moonredfish.InMaintenanceWindowOnResetSettingsApplyTime,
    ],
    [
      "Immediate", "OnReset", "AtMaintenanceWindowStart", "InMaintenanceWindowOnReset",
    ],
  )
  assert_eq(
    [
      @moonredfish.ImmediateOperationApplyTime,
      @moonredfish.OnResetOperationApplyTime,
      @moonredfish.AtMaintenanceWindowStartOperationApplyTime,
      @moonredfish.InMaintenanceWindowOnResetOperationApplyTime,
      @moonredfish.OnStartUpdateRequestOperationApplyTime,
      @moonredfish.OnTargetResetOperationApplyTime,
    ],
    [
      "Immediate", "OnReset", "AtMaintenanceWindowStart", "InMaintenanceWindowOnReset",
      "OnStartUpdateRequest", "OnTargetReset",
    ],
  )
}

///|
test "settings defaults empty lists and malformed values" {
  assert_true(@moonredfish.Settings::from_json({}).messages is Null)
  let settings = @moonredfish.Settings::from_json({
    "Messages": null,
    "SettingsObject": null,
    "SupportedApplyTimes": null,
  })
  assert_eq(settings.etag.value(), Some(""))
  assert_eq(settings.settings_object.value(), Some(""))
  assert_eq(settings.time.value(), Some(""))
  assert_true(settings.messages is Null)
  assert_true(settings.supported_apply_times is Null)
  let empty = @moonredfish.Settings::from_json({
    "Messages": [],
    "SupportedApplyTimes": [],
  })
  guard empty.messages is Value(empty_messages) else {
    fail("expected empty messages")
  }
  assert_true(empty_messages.is_empty())
  assert_eq(empty.supported_apply_times.value(), Some([]))
  assert_eq(
    @moonredfish.MaintenanceWindow::from_json({}).maintenance_window_duration_in_seconds.value(),
    Some(0UL),
  )
  assert_eq(
    @moonredfish.OperationApplyTimeSupport::from_json({}).maintenance_window_duration_in_seconds.value(),
    Some(0UL),
  )
  assert_true(
    @moonredfish.OperationApplyTimeSupport::from_json({}).supported_values
    is Null,
  )
  assert_eq(
    @moonredfish.PreferredApplyTime::from_json({}).apply_time.value(),
    Some(""),
  )
  for
    raw in (
      [{ "Messages": [1] }, { "SupportedApplyTimes": [false] }] : Array[Json]) {
    assert_true(
      try {
        ignore(@moonredfish.Settings::from_json(raw))
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  for
    raw in (
      [
        { "MaintenanceWindowDurationInSeconds": -1 },
        { "MaintenanceWindowDurationInSeconds": 18446744073709551616.0 },
      ] : Array[Json]) {
    for
      decode in [
        fn() raise { ignore(@moonredfish.MaintenanceWindow::from_json(raw)) },
        fn() raise {
          ignore(@moonredfish.OperationApplyTimeSupport::from_json(raw))
        },
        fn() raise { ignore(@moonredfish.PreferredApplyTime::from_json(raw)) },
      ] {
      assert_true(
        try {
          decode()
          false
        } catch {
          @moonredfish.InvalidResponse(_) => true
          _ => false
        },
      )
    }
  }
  assert_true(
    try {
      ignore(@moonredfish.PreferredApplyTime::from_json({ "ApplyTime": 1 }))
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
}

///|
async test "maintenance window links are nil without reads and fetched otherwise" {
  let client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  assert_true(
    @moonredfish.Settings::from_json({}).maintenance_window_resource(client)
    is Null,
  )
  assert_true(
    @moonredfish.OperationApplyTimeSupport::from_json({}).maintenance_window_resource(
      client,
    )
    is Null,
  )
  let path = "/redfish/v1/AccountServiceBudgetTest"
  let link : Json = {
    "@odata.id": @json.to_json(path),
    "Id": "MustNotUseInline",
  }
  let body = "{\"Id\":\"Window\",\"@odata.id\":\"" + path + "\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let settings = @moonredfish.Settings::from_json({
      "MaintenanceWindowResource": link,
    })
    guard settings.maintenance_window_resource(client) is Value(resource) else {
      fail("expected maintenance resource")
    }
    assert_eq(resource.id, Some("Window"))
  })
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let support = @moonredfish.OperationApplyTimeSupport::from_json({
      "MaintenanceWindowResource": link,
    })
    guard support.maintenance_window_resource(client) is Value(resource) else {
      fail("expected operation maintenance resource")
    }
    assert_eq(resource.id, Some("Window"))
  })
}
