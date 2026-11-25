package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisAssemblyInventory(t *testing.T) {
	const chassis = "/redfish/v1/Chassis/rack"
	const assembly = chassis + "/Parts/catalog"
	const source = chassis + "/Parts/board-image"
	payload := fmt.Sprintf(`{"Id":"catalog","Assemblies@odata.count":4,"Assemblies":[
	  {"MemberId":"0","Model":"Demo system board","PartNumber":"DEMO-B-1","SKU":"DEMO-BOARD-SKU",
	   "SerialNumber":"SYNTHETIC-0001","SparePartNumber":"DEMO-B-SPARE","Producer":"Demo factory",
	   "Vendor":"Demo supplier","Version":"2","EngineeringChangeLevel":"B","ISOCountryCodeOfOrigin":"US",
	   "ProductionDate":"2025-01-01T00:00:00Z","PhysicalContext":"SystemBoard","BinaryDataURI":%q,
	   "Replaceable":true,"Location":{"PartLocation":{"ServiceLabel":"System board"}},"Status":{"Health":"OK"}},
	  {"MemberId":"1","Model":"Demo backplane","SerialNumber":null,"Replaceable":false,"Status":{"Health":"Warning"}}
	]}`, source)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		chassis:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Assembly":{"@odata.id":%q}}`, assembly)),
		assembly: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	rack, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	got, err := rack.Assembly()
	if err != nil || got == nil || got.AssembliesCount != 4 || len(got.Assemblies) != 2 {
		t.Fatalf("expected declared assembly with a separate reported count: %+v %v", got, err)
	}
	board, backplane := got.Assemblies[0], got.Assemblies[1]
	if board.MemberID != "0" || board.Model != "Demo system board" || board.PartNumber != "DEMO-B-1" ||
		board.SKU != "DEMO-BOARD-SKU" || board.SerialNumber != "SYNTHETIC-0001" ||
		board.SparePartNumber != "DEMO-B-SPARE" || board.Producer != "Demo factory" || board.Vendor != "Demo supplier" ||
		board.Version != "2" || board.EngineeringChangeLevel != "B" || board.ISOCountryCodeOfOrigin != "US" ||
		board.ProductionDate != "2025-01-01T00:00:00Z" || board.PhysicalContext != "SystemBoard" ||
		board.BinaryDataURI != source || !board.Replaceable || board.Status.Health != "OK" ||
		backplane.MemberID != "1" || backplane.Model != "Demo backplane" || backplane.Replaceable ||
		backplane.Status.Health != "Warning" {
		t.Fatalf("unexpected selected parts: %+v %+v", board, backplane)
	}
	direct, err := schemas.GetAssembly(f, assembly)
	if err != nil || direct == nil || direct.ID != got.ID || direct.AssembliesCount != 4 {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{chassis, assembly, assembly}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}

func TestAssemblyOptionalBoolReference(t *testing.T) {
	const catalog = "/redfish/v1/Chassis/rack/Parts/catalog"
	const payload = `{"Assemblies":[
	  {"MemberId":"0"},
	  {"MemberId":"1","Replaceable":null,"ReadyToRemove":null},
	  {"MemberId":"2","Replaceable":false,"ReadyToRemove":false},
	  {"MemberId":"3","Replaceable":true,"ReadyToRemove":true},
	  {"MemberId":"4","Replaceable":false,"ReadyToRemove":true}
	]}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		catalog: driveVolumeReply(http.StatusOK, payload),
	}}
	result, err := schemas.GetAssembly(f, catalog)
	if err != nil || result == nil || len(result.Assemblies) != 5 {
		t.Fatalf("expected reported records: %+v %v", result, err)
	}
	for i, part := range result.Assemblies {
		// The pinned native Go bools collapse absent, null, and false.
		wantReplaceable := i == 3
		wantReadyToRemove := i >= 3
		if part.Replaceable != wantReplaceable || part.ReadyToRemove != wantReadyToRemove {
			t.Fatalf("unexpected reference bool behavior on record %d: %+v", i, part)
		}
	}
	if !slices.Equal(f.calls, []string{catalog}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
