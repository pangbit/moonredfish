package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveMetricsInventory(t *testing.T) {
	const drive = "/redfish/v1/Chassis/rack/Drives/disk0"
	const metrics = drive + "/Telemetry/counters"
	const payload = `{"Id":"metrics","BadBlockCount":0,"CorrectableIOReadErrorCount":9007199254740993,
	  "CorrectableIOWriteErrorCount":null,"UncorrectableIOReadErrorCount":2,
	  "NativeCommandQueueDepth":4,"ReadIOKiBytes":9223372036854775807,"WriteIOKiBytes":9007199254740995,
	  "LifetimeStartDateTime":"2026-01-01T00:00:00Z","PowerOnHours":341.5,"NVMeSMART":{}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		drive:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"disk0","Metrics":{"@odata.id":%q}}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	disk, err := schemas.GetDrive(f, drive)
	if err != nil {
		t.Fatal(err)
	}
	got, err := disk.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected advertised drive metrics: %v", err)
	}
	for _, tc := range []struct {
		name string
		got  *int
		want int64
	}{
		{"bad blocks", got.BadBlockCount, 0},
		{"correctable reads", got.CorrectableIOReadErrorCount, 9007199254740993},
		{"uncorrectable reads", got.UncorrectableIOReadErrorCount, 2},
		{"queue depth", got.NativeCommandQueueDepth, 4},
		{"read KiB", got.ReadIOKiBytes, 9223372036854775807},
		{"write KiB", got.WriteIOKiBytes, 9007199254740995},
	} {
		if tc.got == nil || int64(*tc.got) != tc.want {
			t.Errorf("%s: expected an exact reported %d", tc.name, tc.want)
		}
	}
	if got.CorrectableIOWriteErrorCount != nil || got.UncorrectableIOWriteErrorCount != nil ||
		got.LifetimeStartDateTime != "2026-01-01T00:00:00Z" || got.PowerOnHours == nil || *got.PowerOnHours != 341.5 {
		t.Fatalf("unexpected optional fields or lifetime information: %+v", got)
	}
	direct, err := schemas.GetDriveMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID ||
		direct.ReadIOKiBytes == nil || int64(*direct.ReadIOKiBytes) != 9223372036854775807 {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{drive, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
