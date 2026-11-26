package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemMemoryDomains(t *testing.T) {
	const owner = "/redfish/v1/Systems/host"
	const dimmsOnly = "/redfish/v1/Systems/dimm-only"
	const page = owner + "/Domains"
	const missing = page + "/unavailable"
	f := savedComputeFixture(t, "system-memory-domains")
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	system, err := schemas.GetComputerSystem(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := system.MemoryDomains()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected domain identities or order: %v", items)
	}
	b, a := items[0].Status, items[1].Status
	if b.State != "Enabled" || b.Health != "OK" || b.HealthRollup != "Warning" ||
		a.State != "" || a.Health != "" || a.HealthRollup != "" {
		t.Fatal("unexpected domain status fields")
	}
	if !items[0].AllowsMirroring || !items[0].AllowsSparing || items[1].AllowsMirroring || items[1].AllowsSparing {
		t.Fatal("expected both capabilities on B and zero-valued flags on A")
	}
	if items[0].MemorySizeMiB == nil || *items[0].MemorySizeMiB != 65536 ||
		items[1].MemorySizeMiB == nil || *items[1].MemorySizeMiB != 0 {
		t.Fatal("unexpected domain capacities")
	}
	other, err := schemas.GetComputerSystem(f, dimmsOnly)
	if err != nil {
		t.Fatal(err)
	}
	if extra, err := other.MemoryDomains(); extra != nil || err != nil {
		t.Fatalf("system without a domain collection returned %v, %v", extra, err)
	}
	want := []string{owner, dimmsOnly, page, page + "?cursor=next", page + "/B", missing, page + "/A"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("requests = %v, want %v", f.calls, want)
	}
}

func TestChunkInterleaveSets(t *testing.T) {
	const chunkPath = "/redfish/v1/Systems/host/Domains/B/Chunks/low"
	f := savedComputeFixture(t, "system-memory-domains")
	chunk, err := schemas.GetMemoryChunks(f, chunkPath)
	if err != nil {
		t.Fatal(err)
	}
	// The public Memory method fetches a DIMM. Decode the saved link with
	// the same GoFish Link decoder to compare declarations without that GET.
	var saved struct {
		InterleaveSets []struct{ Memory schemas.Link }
	}
	if err := json.Unmarshal(chunk.RawData, &saved); err != nil {
		t.Fatal(err)
	}
	want := []struct {
		uri string
		mib int
	}{
		{"/redfish/v1/Systems/host/Memory/2", 2048},
		{"/redfish/v1/Systems/host/Memory/1", 1024},
	}
	if len(chunk.InterleaveSets) != len(want) || len(saved.InterleaveSets) != len(want) {
		t.Fatal("expected two interleave entries")
	}
	for i, entry := range chunk.InterleaveSets {
		if saved.InterleaveSets[i].Memory.String() != want[i].uri || entry.SizeMiB == nil || *entry.SizeMiB != want[i].mib {
			t.Fatalf("unexpected DIMM declaration or region size at entry %d", i)
		}
	}
	if chunk.MemoryChunkSizeMiB != nil || !slices.Equal(f.calls, []string{chunkPath}) {
		t.Fatalf("expected an unreported chunk size and only the chunk request, got %v", f.calls)
	}
}

func TestChunkMediaLocation(t *testing.T) {
	for _, location := range []schemas.MediaLocation{
		schemas.LocalMediaLocation, schemas.RemoteMediaLocation, schemas.MixedMediaLocation,
		"VendorFuture", " Mixed ", "",
	} {
		body, err := json.Marshal(map[string]schemas.MediaLocation{"MediaLocation": location})
		if err != nil {
			t.Fatal(err)
		}
		var chunk schemas.MemoryChunks
		if err := json.Unmarshal(body, &chunk); err != nil || chunk.MediaLocation != location {
			t.Fatalf("MediaLocation %q decoded as %q (%v)", location, chunk.MediaLocation, err)
		}
	}
	for _, body := range []string{`{}`, `{"MediaLocation":null}`} {
		var chunk schemas.MemoryChunks
		if err := json.Unmarshal([]byte(body), &chunk); err != nil || chunk.MediaLocation != "" {
			t.Fatalf("expected GoFish's empty string for %s, got %q (%v)", body, chunk.MediaLocation, err)
		}
	}
}

func TestDomainMemoryChunks(t *testing.T) {
	const domains = "/redfish/v1/Systems/host/Domains"
	const page = domains + "/B/Chunks"
	const missing = page + "/offline"
	f := savedComputeFixture(t, "system-memory-domains")
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	b, err := schemas.GetMemoryDomain(f, domains+"/B")
	if err != nil {
		t.Fatal(err)
	}
	chunks, err := b.MemoryChunks()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(chunks) != 2 || chunks[0].ID != "high" || chunks[1].ID != "low" {
		t.Fatalf("unexpected chunk identities or order: %v", chunks)
	}
	high, low := chunks[0].Status, chunks[1].Status
	if high.State != "Disabled" || high.Health != "Critical" || high.HealthRollup != "" ||
		low.State != "" || low.Health != "" || low.HealthRollup != "" {
		t.Fatal("unexpected chunk status fields")
	}
	if chunks[0].MediaLocation != schemas.RemoteMediaLocation || chunks[1].MediaLocation != "" {
		t.Fatal("expected Remote on high and an unreported media location on low")
	}
	// GoFish's plain bool fields decode both omitted and explicit false as false.
	if !b.AllowsMirroring || !b.AllowsSparing || chunks[0].IsMirrorEnabled || chunks[0].IsSpare ||
		chunks[1].IsMirrorEnabled || chunks[1].IsSpare {
		t.Fatal("unexpected domain capabilities or chunk flags")
	}
	if chunks[0].MemoryChunkSizeMiB == nil || *chunks[0].MemoryChunkSizeMiB != 4096 || chunks[1].MemoryChunkSizeMiB != nil {
		t.Fatal("expected 4096 MiB for high and an unreported size for low")
	}
	a, err := schemas.GetMemoryDomain(f, domains+"/A")
	if err != nil {
		t.Fatal(err)
	}
	if extra, err := a.MemoryChunks(); extra != nil || err != nil {
		t.Fatalf("domain without a collection returned %v, %v", extra, err)
	}
	want := []string{domains + "/B", page, page + "?cursor=more", page + "/high", missing, page + "/low", domains + "/A"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("requests = %v, want %v", f.calls, want)
	}
}
