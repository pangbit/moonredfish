// Synthetic Key resource reads. Returned strings are never parsed or used.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func keyOEM(raw json.RawMessage) any {
	if raw == nil {
		return map[string]any{"state": "missing"}
	}
	if string(raw) == "null" {
		return map[string]any{"state": "nil"}
	}
	var value any
	must(json.Unmarshal(raw, &value), "key OEM projection")
	return parityValue(value)
}

func keyJSON(item *schemas.Key) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"KeyString":       parityValue(item.KeyString),
		"KeyType":         parityValue(item.KeyType),
		"UserDescription": parityValue(item.UserDescription),
		"ODataContext":    parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
		"NVMeoF": map[string]any{
			"HostKeyId":               parityValue(item.NVMeoF.HostKeyID),
			"NQN":                     parityValue(item.NVMeoF.NQN),
			"OEMSecurityProtocolType": parityValue(item.NVMeoF.OEMSecurityProtocolType),
			"SecureHashAllowList":     bootStrings(item.NVMeoF.SecureHashAllowList),
			"SecurityProtocolType":    parityValue(item.NVMeoF.SecurityProtocolType),
		},
		"SSH": map[string]any{
			"Comment":              parityValue(item.SSH.Comment),
			"Fingerprint":          parityValue(item.SSH.Fingerprint),
			"RemoteServerHostName": parityValue(item.SSH.RemoteServerHostName),
		},
	}}
}

func keyInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/KeyTests")
	must(err, "key manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct{ Cases []struct{ ID, URI string } }
	must(json.NewDecoder(resp.Body).Decode(&manifest), "key manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		item, err := schemas.GetKey(c, probe.URI)
		var val any
		if err == nil {
			val = keyJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": val}
	}
	return map[string]any{"cases": out}
}
