package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func volumeFixtureResponse(code int, body string) *http.Response {
	return &http.Response{StatusCode: code, Body: io.NopCloser(strings.NewReader(body))}
}

func TestStorageVolumesRetainsReadableMembers(t *testing.T) {
	const page = "/redfish/v1/Systems/Synthetic/Storage/1/Volumes"
	const next = page + "?$skip=2"
	const missing = page + "/missing"
	client := &schemas.TestClient{
		CustomReturnForActions: map[string][]any{
			http.MethodGet: {
				volumeFixtureResponse(200, `{"Members":[{"Id":"first","RAIDType":"RAID1"},{"@odata.id":"`+missing+`"}],"Members@odata.nextLink":"`+next+`"}`),
				volumeFixtureResponse(200, `{"Members":[{"Id":"second","RAIDType":"RAID5"}]}`),
				volumeFixtureResponse(404, `{}`),
			},
		},
	}
	var storage schemas.Storage
	if err := json.Unmarshal([]byte(`{"Volumes":{"@odata.id":"`+page+`"}}`), &storage); err != nil {
		t.Fatal("could not decode synthetic storage")
	}
	storage.SetClient(client)
	volumes, err := storage.Volumes()
	if len(volumes) != 2 || volumes[0].ID != "first" || volumes[1].ID != "second" ||
		volumes[0].RAIDType != "RAID1" || volumes[1].RAIDType != "RAID5" {
		t.Fatal("expected both readable volumes in service order")
	}
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatal("expected one HTTP 404 for the missing member URI")
	}
	calls := client.CapturedCalls()
	want := []string{page, next, missing}
	if len(calls) != len(want) {
		t.Fatalf("got %d requests, want %d", len(calls), len(want))
	}
	for i, uri := range want {
		if calls[i].URL != uri || calls[i].Action != http.MethodGet {
			t.Fatalf("unexpected request at position %d", i)
		}
	}
}

func TestVolumeOptimumIOSize(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	cases := []struct {
		name string
		body string
		want string
	}{
		{"missing", `{}`, "null"},
		{"null", `{"OptimumIOSizeBytes":null}`, "null"},
		{"zero", `{"OptimumIOSizeBytes":0}`, "0"},
		{"stripe_size", `{"OptimumIOSizeBytes":131072}`, "131072"},
		{"beyond_double_precision", `{"OptimumIOSizeBytes":9007199254740993}`, "9007199254740993"},
		{"int64_max", `{"OptimumIOSizeBytes":9223372036854775807}`, "9223372036854775807"},
		{"overflow", `{"OptimumIOSizeBytes":9223372036854775808}`, "invalid"},
		{"decimal", `{"OptimumIOSizeBytes":131072.0}`, "invalid"},
		{"string", `{"OptimumIOSizeBytes":"131072"}`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			var volume schemas.Volume
			got := "null"
			if err := json.Unmarshal([]byte(probe.body), &volume); err != nil {
				got = "invalid"
			} else if volume.OptimumIOSizeBytes != nil {
				got = strconv.Itoa(*volume.OptimumIOSizeBytes)
			}
			if got != probe.want {
				t.Fatalf("got %s, want %s", got, probe.want)
			}
		})
	}
	t.Run("linked_member", func(t *testing.T) {
		const page = "/redfish/v1/Systems/Synthetic/Storage/1/Volumes"
		const member = page + "/stripe"
		client := &schemas.TestClient{
			CustomReturnForActions: map[string][]any{
				http.MethodGet: {
					volumeFixtureResponse(200, `{"Members":[{"@odata.id":"`+member+`"}]}`),
					volumeFixtureResponse(200, `{"Id":"stripe","BlockSizeBytes":4096,"OptimumIOSizeBytes":9007199254740993}`),
				},
			},
		}
		var storage schemas.Storage
		if err := json.Unmarshal([]byte(`{"Volumes":{"@odata.id":"`+page+`"}}`), &storage); err != nil {
			t.Fatal("could not decode synthetic storage")
		}
		storage.SetClient(client)
		volumes, err := storage.Volumes()
		if err != nil || len(volumes) != 1 || volumes[0].ID != "stripe" {
			t.Fatal("expected one linked volume")
		}
		if size := volumes[0].OptimumIOSizeBytes; size == nil || int64(*size) != 9007199254740993 {
			t.Fatal("expected the exact optimum I/O size")
		}
		calls := client.CapturedCalls()
		if len(calls) != 2 || calls[0].URL != page || calls[1].URL != member {
			t.Fatal("expected the collection and linked volume requests")
		}
	})
}

func TestSavedVolumeUsage(t *testing.T) {
	for _, tc := range []struct {
		body  string
		usage schemas.VolumeUsageType
		boot  bool
		lun   string
	}{
		{`{"VolumeUsage":"SystemData","IsBootCapable":false,"LogicalUnitNumber":0}`, "SystemData", false, "0"},
		{`{"VolumeUsage":"FutureUsage"}`, "FutureUsage", false, ""},
		{`{"IsBootCapable":true,"LogicalUnitNumber":9007199254740993}`, "", true, "9007199254740993"},
		{`{"VolumeUsage":null,"IsBootCapable":null,"LogicalUnitNumber":null}`, "", false, ""},
		{`{"Id":"7","Name":"Boot volume"}`, "", false, ""},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		var lun string
		if volume.LogicalUnitNumber != nil {
			lun = strconv.Itoa(*volume.LogicalUnitNumber)
		}
		if volume.VolumeUsage != tc.usage || volume.IsBootCapable != tc.boot || lun != tc.lun {
			t.Errorf("got volume usage %q, boot capability %v, LUN %q for %s", volume.VolumeUsage, volume.IsBootCapable, lun, tc.body)
		}
	}
}

func TestSavedVolumeProvisioning(t *testing.T) {
	for _, tc := range []struct {
		body         string
		compressed   bool
		deduplicated bool
		policy       schemas.ProvisioningPolicy
	}{
		{`{"Compressed":false,"Deduplicated":true,"ProvisioningPolicy":"Thin"}`, false, true, schemas.ThinProvisioningPolicy},
		{`{"Compressed":true,"Deduplicated":false,"ProvisioningPolicy":"FuturePolicy"}`, true, false, "FuturePolicy"},
		{`{"ProvisioningPolicy":"Fixed"}`, false, false, schemas.FixedProvisioningPolicy},
		{`{"Compressed":null,"Deduplicated":null,"ProvisioningPolicy":null}`, false, false, ""},
		{`{"CapacityBytes":0,"VolumeUsage":"Data"}`, false, false, ""},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		if volume.Compressed != tc.compressed || volume.Deduplicated != tc.deduplicated || volume.ProvisioningPolicy != tc.policy {
			t.Errorf("got compressed %v, deduplicated %v, policy %q for %s", volume.Compressed, volume.Deduplicated, volume.ProvisioningPolicy, tc.body)
		}
	}
}

func TestSavedVolumeDeclaredCounts(t *testing.T) {
	large := "12345"
	if strconv.IntSize == 64 {
		large = "9007199254740993"
	}
	for _, tc := range []struct {
		body        string
		span        string
		connections string
		recoverable string
	}{
		{fmt.Sprintf(`{"MediaSpanCount":4,"Connections":[{"@odata.id":"/redfish/v1/StorageServices/demo/Connections/C1"}],"Connections@odata.count":%s,"RecoverableCapacitySourceCount":0,"RecoverableCapacitySource@odata.count":11}`, large), "4", large, "0"},
		{fmt.Sprintf(`{"MediaSpanCount":%s,"Connections@odata.count":0,"RecoverableCapacitySourceCount":%s}`, large, large), large, "0", large},
		{`{"MediaSpanCount":0,"Connections@odata.count":null,"RecoverableCapacitySourceCount":null}`, "0", "0", ""},
		{`{"MediaSpanCount":null,"Connections":[],"Links":{"Connections@odata.count":4},"RecoverableCapacitySource@odata.count":7,"CapacitySources@odata.count":9}`, "", "0", ""},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		var span, recoverable string
		if volume.MediaSpanCount != nil {
			span = strconv.Itoa(*volume.MediaSpanCount)
		}
		if volume.RecoverableCapacitySourceCount != nil {
			recoverable = strconv.Itoa(*volume.RecoverableCapacitySourceCount)
		}
		if span != tc.span || strconv.Itoa(volume.ConnectionsCount) != tc.connections || recoverable != tc.recoverable {
			t.Errorf("got span %q, connections %d, recoverable sources %q for %s", span, volume.ConnectionsCount, recoverable, tc.body)
		}
	}
}

func TestSavedVolumeIdentityStrings(t *testing.T) {
	for _, tc := range []struct {
		body string
		want [4]string
	}{
		{`{"Name":"Logical volume A","DisplayName":"  Synthetic archive  ","Manufacturer":"Demo Volume Works","Model":"0007-VOL","Identifiers":[{"DurableName":"different-id"}]}`,
			[4]string{"Logical volume A", "  Synthetic archive  ", "Demo Volume Works", "0007-VOL"}},
		{`{"Name":"Logical volume A","Identifiers":[{"DurableName":"id-only"}]}`, [4]string{"Logical volume A", "", "", ""}},
		{`{"DisplayName":"","Manufacturer":null,"Model":"0002"}`, [4]string{"", "", "", "0002"}},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		if got := [4]string{volume.Name, volume.DisplayName, volume.Manufacturer, volume.Model}; got != tc.want {
			t.Errorf("saved volume identity: got %q, want %q", got, tc.want)
		}
	}
}

func TestSavedVolumeAccessCapabilities(t *testing.T) {
	for _, tc := range []struct {
		body string
		caps []schemas.StorageAccessCapability
		mode bool
	}{
		{`{"AccessCapabilities":["Read",null,"","FutureCapability","Read"],"IOPerfModeEnabled":false}`,
			[]schemas.StorageAccessCapability{"Read", "", "", "FutureCapability", "Read"}, false},
		{`{"AccessCapabilities":[],"IOPerfModeEnabled":true}`, []schemas.StorageAccessCapability{}, true},
		{`{"AccessCapabilities":["Streaming"]}`, []schemas.StorageAccessCapability{schemas.StreamingStorageAccessCapability}, false},
		{`{"AccessCapabilities":null,"IOPerfModeEnabled":null}`, nil, false},
		{`{"VolumeUsage":"Data"}`, nil, false},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		if (volume.AccessCapabilities == nil) != (tc.caps == nil) || !slices.Equal(volume.AccessCapabilities, tc.caps) || volume.IOPerfModeEnabled != tc.mode {
			t.Errorf("got capabilities %#v and I/O performance mode %t for %s", volume.AccessCapabilities, volume.IOPerfModeEnabled, tc.body)
		}
	}
}
