// Actual GetObjects-based certificate link-array methods; synthetic GETs only.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func certificateLinkArrayInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/CertificateLinkArrayTests")
	must(err, "certificate link-array manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, Kind, URI string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "certificate link-array JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var items []*schemas.Certificate
		var err error
		switch probe.Kind {
		case "located":
			owner, ownerErr := schemas.GetCertificateLocations(c, probe.URI)
			must(ownerErr, "certificate locations owner")
			items, err = owner.Certificates()
		case "subjects":
			owner, ownerErr := schemas.GetCertificate(c, probe.URI)
			must(ownerErr, "subject certificate owner")
			items, err = owner.Subjects()
		default:
			panic("unexpected certificate link-array family")
		}
		out[probe.ID] = typedCollectionJSON(items, err, navigationCertificateJSON)
	}
	return map[string]any{"cases": out}
}
