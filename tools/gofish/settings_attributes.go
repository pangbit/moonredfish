// Synthetic SettingsAttributes helpers only; no settings mutations.
package main

import (
	"encoding/json"
	"strconv"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func settingsAttributeSuccess(value any) any {
	return map[string]any{"ok": true, "error": "", "value": value}
}

func settingsAttributeCall(attributes schemas.SettingsAttributes, name, operation string) (result any) {
	defer func() {
		if recover() != nil {
			result = map[string]any{"ok": false, "error": "type", "value": nil}
		}
	}()
	switch operation {
	case "string":
		return settingsAttributeSuccess(attributes.String(name))
	case "float64":
		return settingsAttributeSuccess(attributes.Float64(name))
	case "int":
		return settingsAttributeSuccess(strconv.FormatInt(int64(attributes.Int(name)), 10))
	case "bool":
		return settingsAttributeSuccess(attributes.Bool(name))
	default:
		panic("unexpected settings attribute operation")
	}
}

func settingsAttributesInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SettingsAttributeTests")
	must(err, "settings attribute manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation, Name string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "settings attribute manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var input map[string]any
		must(decodeSyntheticJSON(c, probe.URI, &input), "settings attribute input")
		out[probe.ID] = settingsAttributeCall(schemas.SettingsAttributes(input), probe.Name, probe.Operation)
	}
	return map[string]any{"cases": out}
}
