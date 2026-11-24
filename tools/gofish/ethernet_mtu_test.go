package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestEthernetMTU(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	const prefix = `{"InterfaceEnabled":true,"LinkStatus":"LinkUp"`
	cases := []struct {
		name   string
		suffix string
		want   string
	}{
		{"standard_mtu", `,"MTUSize":1500`, "1500"},
		{"jumbo_mtu", `,"MTUSize":9000`, "9000"},
		{"missing", ``, "null"},
		{"null", `,"MTUSize":null`, "null"},
		{"zero", `,"MTUSize":0`, "0"},
		{"int64_min", `,"MTUSize":-9223372036854775808`, "-9223372036854775808"},
		{"int64_max", `,"MTUSize":9223372036854775807`, "9223372036854775807"},
		{"underflow", `,"MTUSize":-9223372036854775809`, "invalid"},
		{"overflow", `,"MTUSize":9223372036854775808`, "invalid"},
		{"decimal", `,"MTUSize":1500.0`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			var ethernet schemas.EthernetInterface
			got := "null"
			if err := json.Unmarshal([]byte(prefix+probe.suffix+"}"), &ethernet); err != nil {
				got = "invalid"
			} else {
				if !ethernet.InterfaceEnabled || ethernet.LinkStatus != schemas.LinkUpLinkStatus {
					t.Fatal("unexpected synthetic interface state")
				}
				if mtu := ethernet.MTUSize; mtu != nil {
					got = strconv.Itoa(*mtu)
				}
			}
			if got != probe.want {
				t.Fatalf("got %s, want %s", got, probe.want)
			}
		})
	}
}
