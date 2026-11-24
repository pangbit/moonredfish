// Actual certificate owner and Boot collection calls; synthetic GETs only.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func navigationCertificateJSON(item *schemas.Certificate) any {
	return map[string]any{
		"uri": item.ODataID, "id": item.ID,
		"CertificateString":     parityValue(item.CertificateString),
		"Fingerprint":           parityValue(item.Fingerprint),
		"CertificateUsageTypes": bootStrings(item.CertificateUsageTypes),
		"SPDM.SlotId":           actionOptional(item.SPDM.SlotID),
	}
}

func certificateNavigationInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/CertificateNavigationTests")
	must(err, "certificate navigation manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, Kind, URI string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "certificate navigation JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var items []*schemas.Certificate
		var err error
		switch probe.Kind {
		case "system", "boot":
			owner, ownerErr := schemas.GetComputerSystem(c, probe.URI)
			must(ownerErr, "system owner")
			if probe.Kind == "boot" {
				items, err = owner.Boot.Certificates(c)
			} else {
				items, err = owner.Certificates()
			}
		case "database":
			owner, ownerErr := schemas.GetSecureBootDatabase(c, probe.URI)
			must(ownerErr, "database owner")
			items, err = owner.Certificates()
		case "account":
			owner, ownerErr := schemas.GetManagerAccount(c, probe.URI)
			must(ownerErr, "account owner")
			items, err = owner.Certificates()
		case "media":
			owner, ownerErr := schemas.GetVirtualMedia(c, probe.URI)
			must(ownerErr, "media owner")
			items, err = owner.Certificates()
		default:
			panic("unexpected certificate owner family")
		}
		out[probe.ID] = typedCollectionJSON(items, err, navigationCertificateJSON)
	}
	return map[string]any{"cases": out}
}
