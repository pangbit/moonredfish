package main

import (
	"encoding/json"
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

func TestSavedVolumeMetricCounters(t *testing.T) {
	large := "12345"
	if strconv.IntSize == 64 {
		large = "9007199254740995"
	}
	for _, tc := range []struct {
		body string
		want [4]string
	}{
		{fmt.Sprintf(`{"ConsistencyCheckCount":%s,"ConsistencyCheckErrorCount":0,"RebuildErrorCount":2,"StateChangeCount":5,"CorrectableIOReadErrorCount":7}`, large), [4]string{large, "0", "2", "5"}},
		{`{"ConsistencyCheckCount":0,"RebuildErrorCount":null,"StateChangeCount":9}`, [4]string{"0", "", "", "9"}},
		{`{"ConsistencyCheckCount":null,"ConsistencyCheckErrorCount":null,"RebuildErrorCount":null,"StateChangeCount":null}`, [4]string{}},
		{`{"CorrectableIOReadErrorCount":5,"UncorrectableIOWriteErrorCount":4}`, [4]string{}},
	} {
		var metrics schemas.VolumeMetrics
		if err := json.Unmarshal([]byte(tc.body), &metrics); err != nil {
			t.Fatal(err)
		}
		var got [4]string
		for i, value := range [...]*int{metrics.ConsistencyCheckCount, metrics.ConsistencyCheckErrorCount, metrics.RebuildErrorCount, metrics.StateChangeCount} {
			if value != nil {
				got[i] = strconv.Itoa(*value)
			}
		}
		if got != tc.want {
			t.Errorf("reported volume counters: got %v, want %v", got, tc.want)
		}
	}
}

func TestSavedEmbeddedIOStatistics(t *testing.T) {
	// Decode independently captured owners and metrics without constructing a client.
	var fs schemas.FileSystem
	var vol schemas.Volume
	var fm schemas.FileSystemMetrics
	var vm schemas.VolumeMetrics
	var pool schemas.StoragePool
	var service schemas.StorageService
	var pm schemas.StoragePoolMetrics
	var sm schemas.StorageServiceMetrics
	for _, tc := range []struct {
		dst  any
		body string
	}{
		{&fs, `{"IOStatistics":{"ReadIORequests":22,"WriteIOKiBytes":null},"Metrics":{"IOStatistics":{"ReadIORequests":3}}}`},
		{&vol, `{"IOStatistics":{"ReadIORequests":0,"ReadIORequestTime":"PT0.005S"},"Metrics":{"IOStatistics":{"ReadIORequests":11}}}`},
		{&fm, `{"IOStatistics":{"ReadIORequests":3,"WriteIOKiBytes":9}}`},
		{&vm, `{"IOStatistics":{"ReadIORequests":11,"NonIORequests":1}}`},
		{&pool, `{"IOStatistics":{"ReadIORequests":7,"WriteIORequestTime":null},"Metrics":{"IOStatistics":{"ReadIORequests":0}}}`},
		{&pm, `{"IOStatistics":{"ReadIORequests":0}}`},
		{&service, `{"IOStatistics":{"ReadIORequests":45,"WriteIORequests":0,"WriteIORequestTime":"PT0.250S"},"Metrics":{"IOStatistics":{"ReadIORequests":18}}}`},
		{&sm, `{"IOStatistics":{"ReadIORequests":18}}`},
	} {
		if err := json.Unmarshal([]byte(tc.body), tc.dst); err != nil {
			t.Fatal(err)
		}
	}
	for _, tc := range []struct {
		io   schemas.IOStatistics
		want int
	}{
		{fs.IOStatistics, 22}, {vol.IOStatistics, 0}, {fm.IOStatistics, 3}, {vm.IOStatistics, 11},
		{pool.IOStatistics, 7}, {pm.IOStatistics, 0}, {service.IOStatistics, 45}, {sm.IOStatistics, 18},
	} {
		if tc.io.ReadIORequests == nil || *tc.io.ReadIORequests != tc.want {
			t.Errorf("read request count: got %v, want %d", tc.io.ReadIORequests, tc.want)
		}
	}
	if fs.IOStatistics.WriteIOKiBytes != nil || vol.IOStatistics.ReadIORequestTime != "PT0.005S" {
		t.Fatal("unexpected embedded write KiB or read duration")
	}
	if pool.IOStatistics.WriteIORequests != nil || service.IOStatistics.WriteIORequests == nil ||
		*service.IOStatistics.WriteIORequests != 0 || service.IOStatistics.WriteIORequestTime != "PT0.250S" {
		t.Fatal("unexpected saved pool or service I/O")
	}
	var onlyMetrics schemas.Volume
	if err := json.Unmarshal([]byte(`{"Metrics":{"IOStatistics":{"ReadIORequests":11}}}`), &onlyMetrics); err != nil {
		t.Fatal(err)
	}
	if onlyMetrics.IOStatistics.ReadIORequests != nil {
		t.Fatal("embedded read requests unexpectedly populated")
	}
}
