// Synthetic Signature reads only; no verification or signature operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func signatureMetadataJSON(item *schemas.Signature) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"SignatureString": parityValue(item.SignatureString), "SignatureType": parityValue(item.SignatureType),
		"SignatureTypeRegistry": parityValue(item.SignatureTypeRegistry), "UefiSignatureOwner": parityValue(item.UefiSignatureOwner),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func signatureMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SignatureReadTests")
	must(err, "signature manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "signature manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedSignatures(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, signatureMetadataJSON)
			continue
		}
		item, err := schemas.GetSignature(c, probe.URI)
		var value any
		if err == nil {
			value = signatureMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
