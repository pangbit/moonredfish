// Synthetic SessionService reads only; no Update or session mutations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func sessionServiceJSON(item *schemas.SessionService) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"AbsoluteSessionTimeout": policyUnsigned(item.AbsoluteSessionTimeout), "AbsoluteSessionTimeoutEnabled": parityValue(item.AbsoluteSessionTimeoutEnabled),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
		"ServiceEnabled": parityValue(item.ServiceEnabled), "SessionTimeout": policyUnsigned(item.SessionTimeout), "Status": pcieHealth(item.Status)}
}

func sessionServiceSessionJSON(item *schemas.Session) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"UserName": parityValue(item.UserName), "SessionType": parityValue(item.SessionType), "Roles": bootStrings(item.Roles)}
}

func sessionServiceInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SessionServiceTests")
	must(err, "session service manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "session service manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedSessionServices(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, sessionServiceJSON)
			continue
		}
		if probe.Operation == "sessions" {
			service, err := schemas.GetSessionService(c, probe.URI)
			must(err, "session service sessions owner")
			items, err := service.Sessions()
			out[probe.ID] = typedCollectionJSON(items, err, sessionServiceSessionJSON)
			continue
		}
		item, err := schemas.GetSessionService(c, probe.URI)
		var value any
		if err == nil {
			value = sessionServiceJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
