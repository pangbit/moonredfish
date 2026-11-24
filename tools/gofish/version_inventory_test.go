package main

import (
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestUpdateServiceVersionInventory(t *testing.T) {
	const service = "/redfish/v1/UpdateService"
	const firmware = service + "/FirmwareInventory"
	const software = service + "/SoftwareInventory"
	const controller = "/redfish/v1/Systems/node/Storage/array/Controllers/primary"
	for _, kind := range []string{"FirmwareInventory", "SoftwareInventory"} {
		t.Run(kind, func(t *testing.T) {
			path := firmware
			if kind == "SoftwareInventory" {
				path = software
			}
			next := path + "?$skip=2"
			first, missing, last := path+"/B", path+"/unavailable", path+"/A"
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				schemas.DefaultServiceRoot: driveVolumeReply(200, fmt.Sprintf(`{"UpdateService":{"@odata.id":%q}}`, service)),
				service:                    driveVolumeReply(200, fmt.Sprintf(`{"FirmwareInventory":{"@odata.id":%q},"SoftwareInventory":{"@odata.id":%q}}`, firmware, software)),
				path:                       driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
				next:                       driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
				first:                      driveVolumeReply(200, fmt.Sprintf(`{"Id":"B","Version":"2.8","Status":{"State":"Enabled","Health":"OK"},"RelatedItem":[{"@odata.id":%q}]}`, controller)),
				missing:                    driveVolumeReply(404, `{}`),
				last:                       driveVolumeReply(200, `{"Id":"A","Version":"1.4","Status":{"State":"StandbyOffline"},"RelatedItem":[]}`),
				controller:                 driveVolumeReply(200, fmt.Sprintf(`{"@odata.id":%q,"Id":"primary"}`, controller)),
			}}
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			update, err := root.UpdateService()
			if err != nil {
				t.Fatal(err)
			}
			read := update.FirmwareInventory
			if kind == "SoftwareInventory" {
				read = update.SoftwareInventory
			}
			items, err := read()
			var partial *schemas.CollectionError
			if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
				t.Fatalf("expected one missing member at %s, got %v", missing, err)
			}
			if len(items) != 2 || items[0].ID != "B" || items[0].Version != "2.8" || items[0].Status.State != "Enabled" || items[0].Status.Health != "OK" ||
				items[1].ID != "A" || items[1].Version != "1.4" || items[1].Status.State != "StandbyOffline" {
				t.Fatal("unexpected version inventory")
			}
			targets, err := items[0].RelatedItem()
			if err != nil || len(targets) != 1 || targets[0].ODataID != controller {
				t.Fatalf("related controller: %v, %v", targets, err)
			}
		})
	}
}
