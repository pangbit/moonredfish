// AccountService navigation only; no account, role or credential changes.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func accountNavigationInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountNavigationTests")
	must(err, "account navigation manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "account navigation JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		service, err := schemas.GetAccountService(c, probe.URI)
		must(err, "account service owner")
		switch probe.Kind {
		case "account":
			items, err := service.Accounts()
			out[probe.ID] = typedCollectionJSON(items, err, accountAccountJSON)
		case "role":
			items, err := service.Roles()
			out[probe.ID] = typedCollectionJSON(items, err, accountRoleJSON)
		default:
			panic("unexpected navigation family")
		}
	}
	return map[string]any{"cases": out}
}
