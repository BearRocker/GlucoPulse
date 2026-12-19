package main

/*
#cgo LDFLAGS: -landroid
#include <android/multinetwork.h>
*/
import "C"

import (
	"fmt"
	"os"
	"strconv"

	_ "tailscale.com/feature/androidbin"
)

// Only the isolated tsnet process moves. Android enforces VPN and UID policies.
func init() {
	handle, err := strconv.ParseUint(os.Getenv("GP_NETWORK"), 10, 64)
	if err != nil || handle == 0 {
		return
	}
	if C.android_setprocnetwork(C.net_handle_t(handle)) != 0 {
		fmt.Println("FALLBACK")
	}
}
