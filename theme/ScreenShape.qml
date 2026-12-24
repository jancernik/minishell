pragma Singleton

import Quickshell
import qs.theme

// The display's outline. The corner masks fill its complement and the liquid
// field clips to it, so the two cannot disagree.
Singleton {
    id: root

    readonly property int radius: Theme.cornerRadius

    // The masks and the field antialias the same arc separately, which leaves a
    // faint seam. Growing the field this far under the opaque masks hides it.
    readonly property real fieldBleed: 1.5
}
