// Synthetic account/role metadata reads; no credentials, account changes or auth decisions.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func accountAccountJSON(item *schemas.ManagerAccount) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"AccountExpiration":              parityValue(item.AccountExpiration),
		"EmailAddress":                   parityValue(item.EmailAddress),
		"OneTimePasscodeDeliveryAddress": parityValue(item.OneTimePasscodeDeliveryAddress),
		"PasswordExpiration":             parityValue(item.PasswordExpiration),
		"PhoneNumber":                    parityValue(item.PhoneNumber),
		"RoleId":                         parityValue(item.RoleID),
		"UserName":                       parityValue(item.UserName),
		"Enabled":                        parityValue(item.Enabled),
		"HostBootstrapAccount":           parityValue(item.HostBootstrapAccount),
		"Locked":                         parityValue(item.Locked),
		"PasswordChangeRequired":         parityValue(item.PasswordChangeRequired),
		"SecretKeySet":                   parityValue(item.SecretKeySet),
		"StrictAccountTypes":             parityValue(item.StrictAccountTypes),
		"AccountTypes":                   bootStrings(item.AccountTypes),
		"OEMAccountTypes":                bootStrings(item.OEMAccountTypes),
		"MFABypass":                      map[string]any{"BypassTypes": bootStrings(item.MFABypass.BypassTypes)},
	}}
}
func accountRoleJSON(item *schemas.Role) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"AlternateRoleId":    parityValue(item.AlternateRoleID),
		"RoleId":             parityValue(item.RoleID),
		"IsPredefined":       parityValue(item.IsPredefined),
		"Restricted":         parityValue(item.Restricted),
		"AssignedPrivileges": bootStrings(item.AssignedPrivileges),
		"OemPrivileges":      bootStrings(item.OemPrivileges),
	}}
}
func accountInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountTests")
	must(err, "account manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "account manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var val any
		var err error
		switch probe.Kind {
		case "account", "account_role", "certificates":
			var owner *schemas.ManagerAccount
			owner, err = schemas.GetManagerAccount(c, probe.URI)
			if err == nil {
				if probe.Kind == "account" {
					val = accountAccountJSON(owner)
				} else if probe.Kind == "account_role" {
					var role *schemas.Role
					role, err = owner.Role()
					if role == nil {
						val = map[string]any{"state": "nil"}
					} else {
						val = parityValue(accountRoleJSON(role))
					}
				} else {
					var items []*schemas.Certificate
					items, err = owner.Certificates()
					val = bootItems(items, certificateJSON)
				}
			}
		case "role":
			var item *schemas.Role
			item, err = schemas.GetRole(c, probe.URI)
			if err == nil {
				val = accountRoleJSON(item)
			}
		case "service":
			var root *gofish.Service
			root, err = schemas.GetObject[gofish.Service](c, probe.URI)
			if err == nil {
				var service *schemas.AccountService
				service, err = root.AccountService()
				if service == nil {
					val = map[string]any{"state": "nil"}
				} else {
					val = parityValue(taskEntity(&service.Entity))
				}
			}
		case "accounts", "roles":
			var service *schemas.AccountService
			service, err = schemas.GetAccountService(c, probe.URI)
			if err == nil {
				if probe.Kind == "accounts" {
					var items []*schemas.ManagerAccount
					items, err = service.Accounts()
					val = bootItems(items, accountAccountJSON)
				} else {
					var items []*schemas.Role
					items, err = service.Roles()
					val = bootItems(items, accountRoleJSON)
				}
			}
		default:
			panic("invalid account operation")
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": val}
	}
	return map[string]any{"cases": out}
}
