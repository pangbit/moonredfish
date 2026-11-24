// Synthetic KeyPolicy reads only; no Update or key operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func keyPolicyJSON(item *schemas.KeyPolicy) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"IsDefault": parityValue(item.IsDefault), "KeyPolicyType": parityValue(item.KeyPolicyType),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
		"NVMeoF": map[string]any{
			"CipherSuiteAllowList":         bootStrings(item.NVMeoF.CipherSuiteAllowList),
			"DHGroupAllowList":             bootStrings(item.NVMeoF.DHGroupAllowList),
			"OEMSecurityProtocolAllowList": bootStrings(item.NVMeoF.OEMSecurityProtocolAllowList),
			"SecureHashAllowList":          bootStrings(item.NVMeoF.SecureHashAllowList),
			"SecurityProtocolAllowList":    bootStrings(item.NVMeoF.SecurityProtocolAllowList),
			"SecurityTransportAllowList":   bootStrings(item.NVMeoF.SecurityTransportAllowList),
		},
	}}
}

func keyPolicyInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/KeyPolicyTests")
	must(err, "key policy manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "key policy manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedKeyPolicys(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, keyPolicyJSON)
			continue
		}
		item, err := schemas.GetKeyPolicy(c, probe.URI)
		var value any
		if err == nil {
			value = keyPolicyJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
