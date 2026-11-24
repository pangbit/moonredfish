///|
test "account service reports password and lockout policy without applying it" {
  let raw : Json = {
    "AccountLockoutCounterResetAfter": 60,
    "AccountLockoutCounterResetEnabled": true,
    "AccountLockoutDuration": 300,
    "AccountLockoutThreshold": 5,
    "AuthFailureLoggingThreshold": 2,
    "EnforcePasswordHistoryCount": 4,
    "MaxPasswordLength": 32,
    "MinPasswordLength": 64,
    "PasswordExpirationDays": -1,
  }
  let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
  assert_eq(service.resource.json, raw)
  assert_eq(service.account_lockout_counter_reset_after.value(), Some(60UL))
  assert_eq(service.account_lockout_counter_reset_enabled.value(), Some(true))
  assert_eq(service.account_lockout_duration.value(), Some(300UL))
  assert_eq(service.account_lockout_threshold.value(), Some(5UL))
  assert_eq(service.auth_failure_logging_threshold.value(), Some(2UL))
  assert_eq(service.enforce_password_history_count.value(), Some(4UL))
  assert_eq(service.max_password_length.value(), Some(32UL))
  assert_eq(service.min_password_length.value(), Some(64UL))
  assert_eq(service.password_expiration_days.value(), Some(-1L))
}

///|
test "account policy preserves zero versus nil and actual Go false reset default" {
  for
    raw in (
      [
        {},
        {
          "AccountLockoutCounterResetAfter": null,
          "AccountLockoutCounterResetEnabled": null,
          "AccountLockoutDuration": null,
          "AccountLockoutThreshold": null,
          "AuthFailureLoggingThreshold": null,
          "EnforcePasswordHistoryCount": null,
          "MaxPasswordLength": null,
          "MinPasswordLength": null,
          "PasswordExpirationDays": null,
        },
      ] : Array[Json]) {
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    assert_eq(service.account_lockout_counter_reset_after.value(), Some(0UL))
    assert_eq(
      service.account_lockout_counter_reset_enabled.value(),
      Some(false),
    )
    assert_true(service.account_lockout_duration is Null)
    assert_true(service.account_lockout_threshold is Null)
    assert_eq(service.auth_failure_logging_threshold.value(), Some(0UL))
    assert_eq(service.enforce_password_history_count.value(), Some(0UL))
    assert_eq(service.max_password_length.value(), Some(0UL))
    assert_eq(service.min_password_length.value(), Some(0UL))
    assert_true(service.password_expiration_days is Null)
  }
  let service = @moonredfish.parse_resource("/redfish/v1/AccountService", {
    "AccountLockoutDuration": 0,
    "AccountLockoutThreshold": 0,
    "PasswordExpirationDays": 0,
  }).account_service()
  assert_eq(service.account_lockout_duration.value(), Some(0UL))
  assert_eq(service.account_lockout_threshold.value(), Some(0UL))
  assert_eq(service.password_expiration_days.value(), Some(0L))
}

///|
test "account policy keeps exact UInt64 and Int64 wire integers" {
  for
    spelling in [
      "9007199254740993", "9223372036854775808", "18446744073709551614", "18446744073709551615",
    ] {
    let raw = @json.parse(
      "{\"MaxPasswordLength\":" +
      spelling +
      ",\"AccountLockoutDuration\":" +
      spelling +
      "}",
      preserve_number_repr=true,
    )
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    assert_eq(
      service.max_password_length.value().unwrap().to_string(),
      spelling,
    )
    assert_eq(
      service.account_lockout_duration.value().unwrap().to_string(),
      spelling,
    )
  }
  for spelling in ["-9223372036854775808", "9223372036854775807", "-1", "-0"] {
    let raw = @json.parse(
      "{\"PasswordExpirationDays\":" + spelling + "}",
      preserve_number_repr=true,
    )
    let service = @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service()
    assert_eq(
      service.password_expiration_days.value().unwrap().to_string(),
      if spelling == "-0" {
        "0"
      } else {
        spelling
      },
    )
  }
}

///|
test "account policy rejects invalid unsigned signed and reset wire types" {
  for
    text in [
      "{\"MinPasswordLength\":-1}", "{\"AccountLockoutDuration\":-0}", "{\"AuthFailureLoggingThreshold\":1.0}",
      "{\"MaxPasswordLength\":1e2}", "{\"EnforcePasswordHistoryCount\":18446744073709551616}",
      "{\"AccountLockoutCounterResetAfter\":\"60\"}", "{\"AccountLockoutThreshold\":true}",
      "{\"PasswordExpirationDays\":1.0}", "{\"PasswordExpirationDays\":1e2}", "{\"PasswordExpirationDays\":9223372036854775808}",
      "{\"PasswordExpirationDays\":-9223372036854775809}", "{\"AccountLockoutCounterResetEnabled\":1}",
    ] {
    let raw = @json.parse(text, preserve_number_repr=true)
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/AccountService", raw).account_service(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}
