///|
test "account metadata preserves independent reports without deciding access" {
  let raw : Json = {
    "UserName": "synthetic-user",
    "RoleId": "ReportedRole",
    "Enabled": true,
    "Locked": true,
    "PasswordChangeRequired": true,
    "SecretKeySet": false,
    "AccountExpiration": "2000-01-01T00:00:00Z",
    "AccountTypes": ["FutureType", "Redfish", "FutureType"],
    "OEMAccountTypes": ["Synthetic"],
    "Links": { "Role": { "@odata.id": "/redfish/v1/Roles/DifferentLink" } },
    "MFABypass": { "BypassTypes": ["FutureType"] },
  }
  let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw).manager_account()
  assert_eq(account.resource.json, raw)
  assert_eq(account.user_name.value(), Some("synthetic-user"))
  assert_eq(account.role_id.value(), Some("ReportedRole"))
  assert_eq(account.enabled.value(), Some(true))
  assert_eq(account.locked.value(), Some(true))
  assert_eq(account.password_change_required.value(), Some(true))
  assert_eq(account.secret_key_set.value(), Some(false))
  assert_eq(account.account_expiration.value(), Some("2000-01-01T00:00:00Z"))
  assert_eq(
    account.account_types.value(),
    Some(["FutureType", "Redfish", "FutureType"]),
  )
}

///|
test "roles and accounts use GoFish scalar defaults while retaining raw presence" {
  let role = @moonredfish.parse_resource("/redfish/v1/Roles/ResourceId", {
    "Id": "ResourceId",
    "RoleId": "ReportedRoleId",
    "AlternateRoleId": "NotAutomaticallyFollowed",
    "Restricted": true,
    "IsPredefined": null,
    "AssignedPrivileges": ["Login", "FuturePrivilege", "Login"],
    "OemPrivileges": [],
  }).role()
  assert_eq(role.resource.id, Some("ResourceId"))
  assert_eq(role.role_id.value(), Some("ReportedRoleId"))
  assert_eq(role.alternate_role_id.value(), Some("NotAutomaticallyFollowed"))
  assert_eq(role.is_predefined.value(), Some(false))
  assert_true(role.resource.json is { "IsPredefined": Null, .. })
  assert_eq(role.restricted.value(), Some(true))
  assert_eq(
    role.assigned_privileges.value(),
    Some(["Login", "FuturePrivilege", "Login"]),
  )
  assert_eq(role.oem_privileges.value(), Some([]))
  let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", {
    "Enabled": false,
    "Locked": null,
    "AccountTypes": [],
  }).manager_account()
  assert_eq(account.enabled.value(), Some(false))
  assert_eq(account.locked.value(), Some(false))
  assert_eq(account.strict_account_types.value(), Some(false))
  assert_eq(account.account_types.value(), Some([]))
}

///|
test "account and role views reject malformed selected values" {
  for
    raw in (
      [{ "Enabled": "false" }, { "UserName": 1 }, { "MFABypass": "bad" }] :
      Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Accounts/demo", raw).manager_account(),
        )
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
        { "Restricted": 1 },
        { "AssignedPrivileges": [true] },
        { "OemPrivileges": "Synthetic" },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/Roles/demo", raw).role(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
test "account and role null list elements follow Go string slice decoding" {
  let account = @moonredfish.parse_resource("/redfish/v1/Accounts/demo", {
    "AccountTypes": [null, "Redfish", null],
    "MFABypass": { "BypassTypes": [null, "FutureBypass"] },
  }).manager_account()
  assert_eq(account.account_types.value(), Some(["", "Redfish", ""]))
  assert_eq(account.mfa_bypass.bypass_types.value(), Some(["", "FutureBypass"]))
  assert_true(account.oem_account_types is Null)
  assert_true(
    @moonredfish.parse_resource("/redfish/v1/Roles/demo", {}).role().assigned_privileges
    is Null,
  )
}
