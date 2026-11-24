package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestRAIDVolumeControllers(t *testing.T) {
	const owner = "/redfish/v1/Storage/demo/Volumes/raid"
	const disk = "/redfish/v1/Drives/"
	const ctl = "/redfish/v1/Storage/demo/Controllers/"
	body := fmt.Sprintf(`{"Id":"raid","RAIDType":"RAID1","Links":{
	"Drives":[{"@odata.id":%q},{"@odata.id":%q}],"DedicatedSpareDrives":[{"@odata.id":%q}],
	"Controllers":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`,
		disk+"m2", disk+"m1", disk+"s1", ctl+"7", ctl+"5", ctl+"2")
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:       driveVolumeReply(200, body),
		ctl + "7":   driveVolumeReply(200, `{"Id":"7","Model":"Demo-A","FirmwareVersion":"2.4","Status":{"State":"Enabled","Health":"OK","HealthRollup":"Warning"}}`),
		ctl + "5":   driveVolumeReply(404, `{}`),
		ctl + "2":   driveVolumeReply(200, `{"Id":"2","Model":"Demo-B","FirmwareVersion":"1.8","Status":{"State":"Enabled","Health":"Warning","HealthRollup":"Warning"}}`),
		disk + "m2": driveVolumeReply(200, `{"Id":"m2","CapacityBytes":134217728,"BlockSizeBytes":4096}`),
		disk + "m1": driveVolumeReply(200, `{"Id":"m1","CapacityBytes":268435456,"BlockSizeBytes":4096}`),
		disk + "s1": driveVolumeReply(200, `{"Id":"s1","CapacityBytes":536870912,"BlockSizeBytes":4096}`),
	}}
	v, err := schemas.GetVolume(f, owner)
	if err != nil || v.RAIDType != "RAID1" {
		t.Fatalf("expected a RAID1 volume: %v", err)
	}
	cs, err := v.Controllers()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[ctl+"5"]) != http.StatusNotFound {
		t.Fatalf("unexpected controller errors: %v", err)
	}
	if len(cs) != 2 {
		t.Fatalf("got %d controllers", len(cs))
	}
	for i, w := range []struct{ id, model, fw, health string }{{"7", "Demo-A", "2.4", "OK"}, {"2", "Demo-B", "1.8", "Warning"}} {
		c := cs[i]
		if c.ID != w.id || c.Model != w.model || c.FirmwareVersion != w.fw || string(c.Status.Health) != w.health || c.Status.State != "Enabled" || c.Status.HealthRollup != "Warning" {
			t.Fatalf("unexpected data for controller %s", w.id)
		}
	}
	members, err := v.Drives()
	if err != nil || len(members) != 2 || members[0].ID != "m2" || members[1].ID != "m1" {
		t.Fatalf("unexpected member drives: %v", err)
	}
	spares, err := v.DedicatedSpareDrives()
	if err != nil || len(spares) != 1 || spares[0].ID != "s1" {
		t.Fatalf("unexpected dedicated spares: %v", err)
	}
	for i, d := range append(members, spares...) {
		if d.CapacityBytes == nil || *d.CapacityBytes != []int{134217728, 268435456, 536870912}[i] || d.BlockSizeBytes == nil || *d.BlockSizeBytes != 4096 {
			t.Fatalf("unexpected measurements for drive %s", d.ID)
		}
	}
	want := []string{owner, ctl + "7", ctl + "5", ctl + "2", disk + "m2", disk + "m1", disk + "s1"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs = %v, want %v", f.calls, want)
	}
}

func TestVolumeWithoutControllers(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{`{"Links":{"Drives":[{"@odata.id":"/redfish/v1/Drives/m2"}]}}`, `{"Links":{"Controllers":[]}}`} {
		var v schemas.Volume
		if err := json.Unmarshal([]byte(body), &v); err != nil {
			t.Fatal(err)
		}
		v.SetClient(f)
		if cs, err := v.Controllers(); cs != nil || err != nil {
			t.Fatalf("%s: expected no controllers, got %v, %v", body, cs, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
