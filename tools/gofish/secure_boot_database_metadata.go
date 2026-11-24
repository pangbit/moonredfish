// Synthetic SecureBootDatabase reads only; no reset or create operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func secureBootDatabaseMetadataJSON(item *schemas.SecureBootDatabase) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"DatabaseId": parityValue(item.DatabaseID), "ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func secureBootSignatureJSON(item *schemas.Signature) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"SignatureString": parityValue(item.SignatureString), "SignatureType": parityValue(item.SignatureType),
		"SignatureTypeRegistry": parityValue(item.SignatureTypeRegistry), "UefiSignatureOwner": parityValue(item.UefiSignatureOwner)}
}

func secureBootDatabaseMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SecureBootDatabaseReadTests")
	must(err, "secure boot database manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "secure boot database manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedSecureBootDatabases(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, secureBootDatabaseMetadataJSON)
			continue
		}
		if probe.Operation == "signatures" {
			database, err := schemas.GetSecureBootDatabase(c, probe.URI)
			must(err, "secure boot signature owner")
			items, err := database.Signatures()
			out[probe.ID] = typedCollectionJSON(items, err, secureBootSignatureJSON)
			continue
		}
		if probe.Operation == "certificates" {
			database, err := schemas.GetSecureBootDatabase(c, probe.URI)
			must(err, "secure boot certificate owner")
			items, err := database.Certificates()
			out[probe.ID] = typedCollectionJSON(items, err, linkedCertificateJSON)
			continue
		}
		item, err := schemas.GetSecureBootDatabase(c, probe.URI)
		var value any
		if err == nil {
			value = secureBootDatabaseMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
