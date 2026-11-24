// Synthetic BootOption metadata and RelatedItem reads only; no Update or boot changes.
package main

import (
	"encoding/json"
	"strconv"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func bootOptionCount(value int) any {
	return map[string]any{"state": "value", "decimal": strconv.FormatInt(int64(value), 10)}
}

func bootOptionMetadataJSON(item *schemas.BootOption) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"Alias": parityValue(item.Alias), "BootOptionReference": parityValue(item.BootOptionReference),
		"DisplayName": parityValue(item.DisplayName), "UefiDevicePath": parityValue(item.UefiDevicePath), "BootOptionEnabled": parityValue(item.BootOptionEnabled),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM), "RelatedItemCount": bootOptionCount(item.RelatedItemCount),
	}}
}

func bootOptionMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/BootOptionReadTests")
	must(err, "boot option manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "boot option manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedBootOptions(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, bootOptionMetadataJSON)
			continue
		}
		if probe.Operation == "related" {
			option, err := schemas.GetBootOption(c, probe.URI)
			must(err, "related item owner")
			items, err := option.RelatedItem()
			out[probe.ID] = typedCollectionJSON(items, err, taskEntity)
			continue
		}
		item, err := schemas.GetBootOption(c, probe.URI)
		var value any
		if err == nil {
			value = bootOptionMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
