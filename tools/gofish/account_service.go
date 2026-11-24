// Synthetic AccountService policy reads; no configuration or credential operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func accountServiceJSON(s *schemas.AccountService) any {
	return map[string]any{"uri": s.ODataID, "id": s.ID, "fields": map[string]any{
		"HTTPBasicAuth": parityValue(s.HTTPBasicAuth), "LocalAccountAuth": parityValue(s.LocalAccountAuth),
		"ServiceEnabled": parityValue(s.ServiceEnabled), "RequireChangePasswordAction": parityValue(s.RequireChangePasswordAction),
		"PasswordGuidanceMessage": parityValue(s.PasswordGuidanceMessage), "PasswordGuidanceMessageId": parityValue(s.PasswordGuidanceMessageID),
		"RestrictedOemPrivileges": bootStrings(s.RestrictedOemPrivileges), "RestrictedPrivileges": bootStrings(s.RestrictedPrivileges),
		"SupportedAccountTypes": bootStrings(s.SupportedAccountTypes), "SupportedOEMAccountTypes": bootStrings(s.SupportedOEMAccountTypes),
		"Status": map[string]any{"State": parityValue(s.Status.State), "Health": parityValue(s.Status.Health), "HealthRollup": parityValue(s.Status.HealthRollup)},
	}}
}

func accountServiceInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountServiceReadTests")
	must(err, "account service manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "account service manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var value any
		item, err := schemas.GetAccountService(c, probe.URI)
		if err == nil {
			switch probe.Kind {
			case "service":
				value = accountServiceJSON(item)
			case "accounts":
				items, failure := item.Accounts()
				value = map[string]any{"service": accountServiceJSON(item), "collection": typedCollectionJSON(items, failure, func(a *schemas.ManagerAccount) any { return map[string]any{"uri": a.ODataID, "id": a.ID} })}
			case "roles":
				items, failure := item.Roles()
				value = map[string]any{"service": accountServiceJSON(item), "collection": typedCollectionJSON(items, failure, func(r *schemas.Role) any { return map[string]any{"uri": r.ODataID, "id": r.ID} })}
			default:
				panic("account service kind")
			}
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
