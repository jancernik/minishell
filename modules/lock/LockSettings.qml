import Quickshell
import qs.services

// The settings of the lock. They load after the screens are covered, and not at all when an
// earlier lock failed.
Scope {
    readonly property bool face: Config.boolValue("lock.enabled", false) && Config.boolValue("lock.face.enabled", false)
}
