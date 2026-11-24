// Synthetic SecureBoot metadata and database reads only; no Update or ResetKeys.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func secureBootMetadataJSON(item *schemas.SecureBoot) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"SecureBootCurrentBoot": parityValue(item.SecureBootCurrentBoot), "SecureBootMode": parityValue(item.SecureBootMode), "SecureBootEnable": parityValue(item.SecureBootEnable),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func secureBootDatabaseJSON(item *schemas.SecureBootDatabase) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "DatabaseId": parityValue(item.DatabaseID)}
}

func secureBootMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SecureBootReadTests")
	must(err, "secure boot manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "secure boot manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedSecureBoots(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, secureBootMetadataJSON)
			continue
		}
		if probe.Operation == "databases" {
			boot, err := schemas.GetSecureBoot(c, probe.URI)
			must(err, "secure boot database owner")
			items, err := boot.SecureBootDatabases()
			out[probe.ID] = typedCollectionJSON(items, err, secureBootDatabaseJSON)
			continue
		}
		item, err := schemas.GetSecureBoot(c, probe.URI)
		var value any
		if err == nil {
			value = secureBootMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
