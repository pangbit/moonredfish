package main

import (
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
