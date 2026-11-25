package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemDeclaredMetricsAndExactSavings(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
	const metrics = uri + "/Telemetry/live"
	bytes := int64(9007199254740993)
	if strconv.IntSize < 64 {
		bytes = 1024
	}
	linked := fmt.Sprintf(`{"@odata.id":%q,"Id":"live","DeduplicationSavingsBytes":32,"IOStatistics":null}`, metrics)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"live","CompressionSavingsBytes":%d,
				"DeduplicationSavingsBytes":0,"ThinProvisioningSavingsBytes":null,
				"IOStatistics":{"ReadIORequests":0,"WriteIOKiBytes":33,"WriteIORequestTime":"PT0.003S"}},
			"IOStatistics":{"ReadIORequests":22},"ExportedShares":{"@odata.id":%q}}
		`, metrics, bytes, uri+"/unrequested-shares")),
		metrics: driveVolumeReply(http.StatusOK, linked, linked),
	}}
	owner, err := schemas.GetFileSystem(f, uri)
	if err != nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected owner or implicit request: %+v %v %v", owner, err, f.calls)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || first.ODataID != metrics || first.CompressionSavingsBytes == nil ||
		int64(*first.CompressionSavingsBytes) != bytes || first.DeduplicationSavingsBytes == nil ||
		*first.DeduplicationSavingsBytes != 0 || first.ThinProvisioningSavingsBytes != nil ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected inline savings or request: %+v %v %v", first, err, f.calls)
	}
	io := first.IOStatistics
	if io.ReadIORequests == nil || *io.ReadIORequests != 0 || io.WriteIOKiBytes == nil ||
		*io.WriteIOKiBytes != 33 || io.WriteIORequestTime != "PT0.003S" {
		t.Fatalf("unexpected reported I/O observations: %+v", io)
	}
	next, err := owner.Metrics()
	if err != nil || next == nil || next.ODataID != metrics || next.DeduplicationSavingsBytes == nil ||
		*next.DeduplicationSavingsBytes != 32 || next.CompressionSavingsBytes != nil || next.IOStatistics.ReadIORequests != nil ||
		!slices.Equal(f.calls, []string{uri, metrics}) {
		t.Fatalf("unexpected later metrics or extra requests: %+v %v %v", next, err, f.calls)
	}
	direct, err := schemas.GetFileSystemMetrics(f, metrics)
	if err != nil || direct == nil || direct.ODataID != metrics || !slices.Equal(f.calls, []string{uri, metrics, metrics}) {
		t.Fatalf("unexpected explicit metrics read: %+v %v %v", direct, err, f.calls)
	}
}

func TestFileSystemMetricsDoNotUseEmbeddedLegacyIOStatistics(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"IOStatistics":{"ReadIORequests":44},
			"Links":{"Metrics":{"@odata.id":%q}}}`, uri+"/wrong-location")),
	}}
	owner, err := schemas.GetFileSystem(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	metrics, err := owner.Metrics()
	if err != nil || metrics != nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected inferred metrics or request: %+v %v %v", metrics, err, f.calls)
	}
}
