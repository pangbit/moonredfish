// GET-only comparison of non-secret MFA settings and their certificate links.
package main

import (
	"encoding/json"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func mfaCertificateJSON(item *schemas.Certificate) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID}
}

func readMFAService(c *gofish.APIClient, uri string, inline bool) (*schemas.AccountService, error) {
	if !inline {
		return schemas.GetAccountService(c, uri)
	}
	resp, err := c.Get(uri)
	if err != nil {
		return nil, err
	}
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var root gofish.Service
	if err = json.NewDecoder(resp.Body).Decode(&root); err != nil {
		return nil, err
	}
	account, err := root.AccountService()
	if err == nil && (account == nil || account.ODataID != "") {
		panic("expected inline AccountService without URI")
	}
	return account, err
}

func accountMFAInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountMFAReadTests")
	must(err, "MFA manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct {
			ID, URI string
			Inline  bool
		}
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "MFA manifest JSON")
	results := map[string]any{}
	for _, probe := range manifest.Cases {
		account, err := readMFAService(c, probe.URI, probe.Inline)
		var value any
		if err == nil {
			mfa := account.MultiFactorAuth
			ca, caErr := mfa.ClientCertificate.Certificates(c)
			rsa, rsaErr := mfa.SecurID.Certificates(c)
			value = map[string]any{
				"ClientCertificate": map[string]any{
					"CertificateMappingAttribute":     parityValue(mfa.ClientCertificate.CertificateMappingAttribute),
					"Enabled":                         parityValue(mfa.ClientCertificate.Enabled),
					"RespondToUnauthenticatedClients": parityValue(mfa.ClientCertificate.RespondToUnauthenticatedClients),
					"Certificates":                    typedCollectionJSON(ca, caErr, mfaCertificateJSON),
				},
				"GoogleAuthenticator": map[string]any{
					"Enabled":      parityValue(mfa.GoogleAuthenticator.Enabled),
					"SecretKeySet": parityValue(mfa.GoogleAuthenticator.SecretKeySet),
				},
				"MicrosoftAuthenticator": map[string]any{
					"Enabled":      parityValue(mfa.MicrosoftAuthenticator.Enabled),
					"SecretKeySet": parityValue(mfa.MicrosoftAuthenticator.SecretKeySet),
				},
				"OneTimePasscode": map[string]any{"Enabled": parityValue(mfa.OneTimePasscode.Enabled)},
				"SecurID": map[string]any{
					"ClientId":        parityValue(mfa.SecurID.ClientID),
					"ClientSecretSet": parityValue(mfa.SecurID.ClientSecretSet),
					"Enabled":         parityValue(mfa.SecurID.Enabled),
					"ServerURI":       parityValue(mfa.SecurID.ServerURI),
					"Certificates":    typedCollectionJSON(rsa, rsaErr, mfaCertificateJSON),
				},
				"TimeBasedOneTimePassword": map[string]any{
					"Enabled":         parityValue(mfa.TimeBasedOneTimePassword.Enabled),
					"TimeStepSeconds": policyOptionalUnsigned(mfa.TimeBasedOneTimePassword.TimeStepSeconds),
				},
			}
		}
		results[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": results}
}
