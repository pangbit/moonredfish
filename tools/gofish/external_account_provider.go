// GET-only synthetic external provider core reads. No authentication or configuration.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func providerJSON(p *schemas.ExternalAccountProvider) any {
	return map[string]any{"AccountProviderType": parityValue(p.AccountProviderType), "Priority": policyOptionalUnsigned(p.Priority),
		"Retries": policyOptionalSigned(p.Retries), "ServiceAddresses": bootStrings(p.ServiceAddresses),
		"ServiceEnabled": parityValue(p.ServiceEnabled), "TimeoutSeconds": policyOptionalSigned(p.TimeoutSeconds)}
}
func externalProviderInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/ExternalProviderTests")
	must(err, "provider manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "provider JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var value any
		var err error
		switch probe.Kind {
		case "list":
			items, failure := schemas.ListReferencedExternalAccountProviders(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, failure, providerJSON)
			continue
		case "additional", "embedded":
			var s *schemas.AccountService
			s, err = schemas.GetAccountService(c, probe.URI)
			if err == nil {
				if probe.Kind == "additional" {
					items, failure := s.AdditionalExternalAccountProviders()
					out[probe.ID] = typedCollectionJSON(items, failure, providerJSON)
					continue
				}
				value = map[string]any{"ActiveDirectory": providerJSON(&s.ActiveDirectory), "LDAP": providerJSON(&s.LDAP), "OAuth2": providerJSON(&s.OAuth2), "TACACSplus": providerJSON(&s.TACACSplus)}
			}
		case "get", "certificates":
			var p *schemas.ExternalAccountProvider
			p, err = schemas.GetExternalAccountProvider(c, probe.URI)
			if err == nil {
				if probe.Kind == "certificates" {
					items, failure := p.Certificates()
					out[probe.ID] = typedCollectionJSON(items, failure, func(cert *schemas.Certificate) any { return map[string]any{"uri": cert.ODataID, "id": cert.ID} })
					continue
				}
				value = providerJSON(p)
			}
		default:
			panic("provider kind")
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
