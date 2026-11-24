// Synthetic VirtualMedia metadata and certificate reads only; no image or media operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func virtualMediaMetadataJSON(item *schemas.VirtualMedia) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"ConnectedVia": parityValue(item.ConnectedVia), "EjectPolicy": parityValue(item.EjectPolicy), "EjectTimeout": parityValue(item.EjectTimeout),
		"Image": parityValue(item.Image), "ImageName": parityValue(item.ImageName), "MediaType": parityValue(item.MediaType),
		"TransferMethod": parityValue(item.TransferMethod), "TransferProtocolType": parityValue(item.TransferProtocolType), "UserName": parityValue(item.UserName),
		"Inserted": virtualMediaBool(item.Inserted), "VerifyCertificate": parityValue(item.VerifyCertificate), "WriteProtected": virtualMediaBool(item.WriteProtected),
		"MediaTypes": bootStrings(item.MediaTypes), "Status": pcieHealth(item.Status),
		"SupportsMediaEject": item.SupportsMediaEject, "SupportsMediaInsert": item.SupportsMediaInsert,
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func virtualMediaMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/VirtualMediaReadTests")
	must(err, "virtual media manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "virtual media manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedVirtualMedias(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, virtualMediaMetadataJSON)
			continue
		}
		if probe.Operation == "server_certificates" || probe.Operation == "client_certificates" {
			media, err := schemas.GetVirtualMedia(c, probe.URI)
			must(err, "virtual media certificate owner")
			var items []*schemas.Certificate
			if probe.Operation == "server_certificates" {
				items, err = media.Certificates()
			} else {
				items, err = media.ClientCertificates()
			}
			out[probe.ID] = typedCollectionJSON(items, err, linkedCertificateJSON)
			continue
		}
		item, err := schemas.GetVirtualMedia(c, probe.URI)
		var value any
		if err == nil {
			value = virtualMediaMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
