// Synthetic Role and SNMP metadata reads; no authentication or SNMP operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func accountSNMPJSON(item *schemas.ManagerAccount) any {
	s := item.SNMP
	return map[string]any{"uri": item.ODataID, "id": item.ID, "AccountTypes": bootStrings(item.AccountTypes), "SNMP": map[string]any{
		"AuthenticationKey": parityValue(s.AuthenticationKey), "AuthenticationKeySet": parityValue(s.AuthenticationKeySet),
		"AuthenticationProtocol": parityValue(s.AuthenticationProtocol), "EncryptionKey": parityValue(s.EncryptionKey),
		"EncryptionKeySet": parityValue(s.EncryptionKeySet), "EncryptionProtocol": parityValue(s.EncryptionProtocol),
	}}
}

func accountSettingsInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountSettingsTests")
	must(err, "account settings manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "account settings manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var value any
		var err error
		switch probe.Kind {
		case "role":
			var owner *schemas.ManagerAccount
			owner, err = schemas.GetManagerAccount(c, probe.URI)
			if err == nil {
				var role *schemas.Role
				role, err = owner.Role()
				if err == nil {
					if role == nil {
						value = map[string]any{"state": "nil"}
					} else {
						value = parityValue(accountRoleJSON(role))
					}
				}
			}
		case "account":
			var item *schemas.ManagerAccount
			item, err = schemas.GetManagerAccount(c, probe.URI)
			if err == nil {
				value = accountSNMPJSON(item)
			}
		case "direct":
			items, failure := schemas.ListReferencedManagerAccounts(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, failure, accountSNMPJSON)
			continue
		case "accounts":
			var owner *schemas.AccountService
			owner, err = schemas.GetAccountService(c, probe.URI)
			if err == nil {
				items, failure := owner.Accounts()
				out[probe.ID] = typedCollectionJSON(items, failure, accountSNMPJSON)
				continue
			}
		default:
			panic("unexpected settings kind")
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
