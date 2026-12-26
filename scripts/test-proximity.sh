#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcrun swiftc -swift-version 5 BLEUnlock/ProximityEvidence.swift BLEUnlock/PresenceWakePolicy.swift Tests/main.swift -o build/proximity-tests
build/proximity-tests
xcrun swiftc -swift-version 5 BLEUnlock/UnlockTriggerLog.swift Tests/UnlockLog/main.swift -o build/unlock-log-tests
build/unlock-log-tests
