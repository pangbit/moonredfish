package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishVolumeReportedMetrics(t *testing.T) {
	const volume = "/redfish/v1/Systems/node/Storage/array/Volumes/data"
	const metric = volume + "/Telemetry/measurements"
	errors, savings := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		errors, savings = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		volume: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"RAIDType":"RAID1","Metrics":{"@odata.id":%q},
			"Links":{"Drives":[{"@odata.id":"/redfish/v1/Drives/0"}],"StoragePools":[{"@odata.id":"/redfish/v1/StorageServices/demo/Pools/A"}]},
			"IOStatistics":{"ReadIORequests":999}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"live","CorrectableIOReadErrorCount":%d,
			"CorrectableIOWriteErrorCount":0,"UncorrectableIOReadErrorCount":null,
			"UncorrectableIOWriteErrorCount":1,"DeduplicationSavingsBytes":%d,"CompressionSavingsBytes":null,
			"IOStatistics":{"ReadIORequests":11,"ReadIOKiBytes":1024,"WriteIORequests":0,"ReadIORequestTime":"PT1.5S"}
		}`, metric, errors, savings)),
	}}
	owner, err := schemas.GetVolume(f, volume)
	if err != nil || owner == nil || owner.RAIDType != "RAID1" || !slices.Equal(f.calls, []string{volume}) {
		t.Fatalf("unexpected volume metadata or implicit metrics request: %+v %v %v", owner, err, f.calls)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected declared volume metrics: %+v %v", result, err)
	}
	if result.CorrectableIOReadErrorCount == nil || int64(*result.CorrectableIOReadErrorCount) != errors ||
		result.CorrectableIOWriteErrorCount == nil || *result.CorrectableIOWriteErrorCount != 0 ||
		result.UncorrectableIOReadErrorCount != nil || result.UncorrectableIOWriteErrorCount == nil ||
		*result.UncorrectableIOWriteErrorCount != 1 || result.CompressionSavingsBytes != nil ||
		result.DeduplicationSavingsBytes == nil || int64(*result.DeduplicationSavingsBytes) != savings ||
		result.ThinProvisioningSavingsBytes != nil {
		t.Fatalf("unexpected lifetime errors or independent current savings: %+v", result)
	}
	stats := result.IOStatistics
	if stats.ReadIORequests == nil || *stats.ReadIORequests != 11 || stats.ReadIOKiBytes == nil ||
		*stats.ReadIOKiBytes != 1024 || stats.WriteIORequests == nil || *stats.WriteIORequests != 0 ||
		stats.ReadIORequestTime != "PT1.5S" || !slices.Equal(f.calls, []string{volume, metric}) {
		t.Fatalf("unexpected report totals, durations or extra request: %+v %v", stats, f.calls)
	}
}

func TestSwordfishVolumeInlineMetrics(t *testing.T) {
	const volume = "/redfish/v1/Systems/node/Storage/array/Volumes/data"
	const metric = volume + "/Telemetry/measurements"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		volume: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"expanded","CorrectableIOReadErrorCount":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"CorrectableIOReadErrorCount":22}`),
	}}
	owner, err := schemas.GetVolume(f, volume)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || first.CorrectableIOReadErrorCount == nil ||
		*first.CorrectableIOReadErrorCount != 0 || !slices.Equal(f.calls, []string{volume}) {
		t.Fatalf("unexpected inline result: %+v %v %v", first, err, f.calls)
	}
	current, err := owner.Metrics()
	if err != nil || current == nil || current.CorrectableIOReadErrorCount == nil ||
		*current.CorrectableIOReadErrorCount != 22 || !slices.Equal(f.calls, []string{volume, metric}) {
		t.Fatalf("unexpected linked result after consuming inline metrics: %+v %v %v", current, err, f.calls)
	}
}
