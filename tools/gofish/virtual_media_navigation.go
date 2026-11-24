// Actual VirtualMedia collection and owner navigation calls; loopback GETs only.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func virtualMediaNavigationInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/VirtualMediaNavigationTests")
	must(err, "media navigation manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, Kind, URI string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "media navigation JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		switch probe.Kind {
		case "direct":
			items, err := schemas.ListReferencedVirtualMedias(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, virtualMediaJSON)
		case "system":
			owner, ownerErr := schemas.GetComputerSystem(c, probe.URI)
			must(ownerErr, "system owner")
			items, err := owner.VirtualMedia()
			out[probe.ID] = typedCollectionJSON(items, err, virtualMediaJSON)
		case "manager":
			owner, ownerErr := schemas.GetManager(c, probe.URI)
			must(ownerErr, "manager owner")
			items, err := owner.VirtualMedia()
			out[probe.ID] = typedCollectionJSON(items, err, virtualMediaJSON)
		case "client", "server":
			owner, ownerErr := schemas.GetVirtualMedia(c, probe.URI)
			must(ownerErr, "media owner")
			var items []*schemas.Certificate
			var err error
			if probe.Kind == "client" {
				items, err = owner.ClientCertificates()
			} else {
				items, err = owner.Certificates()
			}
			out[probe.ID] = typedCollectionJSON(items, err, navigationCertificateJSON)
		default:
			panic("unexpected media navigation kind")
		}
	}
	return map[string]any{"cases": out}
}
