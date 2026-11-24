///|
// Decimal strings expose integer precision independently of JSON floating-point parsing.
fn policy_unsigned_json(field : @moonredfish.Field[UInt64]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) =>
      { "state": "value", "decimal": @json.to_json(value.to_string()) }
  }
}

///|
fn policy_signed_json(field : @moonredfish.Field[Int64]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) =>
      { "state": "value", "decimal": @json.to_json(value.to_string()) }
  }
}

///|
async fn account_policy_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/AccountPolicyReadTests").json
    is { "Cases": Array(cases), .. } else {
    fail("policy manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe is { "ID": String(id), "URI": String(uri), .. } else {
      fail("policy case")
    }
    out[id] = try {
      let s = c.get_account_service(uri)
      {
        "ok": true,
        "error": "",
        "value": {
          "AccountLockoutCounterResetAfter": policy_unsigned_json(
            s.account_lockout_counter_reset_after,
          ),
          "AccountLockoutCounterResetEnabled": parity_value(
            s.account_lockout_counter_reset_enabled,
          ),
          "AccountLockoutDuration": policy_unsigned_json(
            s.account_lockout_duration,
          ),
          "AccountLockoutThreshold": policy_unsigned_json(
            s.account_lockout_threshold,
          ),
          "AuthFailureLoggingThreshold": policy_unsigned_json(
            s.auth_failure_logging_threshold,
          ),
          "EnforcePasswordHistoryCount": policy_unsigned_json(
            s.enforce_password_history_count,
          ),
          "MaxPasswordLength": policy_unsigned_json(s.max_password_length),
          "MinPasswordLength": policy_unsigned_json(s.min_password_length),
          "PasswordExpirationDays": policy_signed_json(
            s.password_expiration_days,
          ),
        },
      }
    } catch {
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": null }
      _ => fail("unexpected policy error")
    }
  }
  { "cases": @json.to_json(out) }
}
