pragma Singleton

import Quickshell
import Quickshell.Hyprland

// Shows, hides and toggles presentations by id on one monitor, for requests
// from outside QML such as IPC. Each monitor keeps its own state. Triggers
// inside QML use direct references.
Singleton {
    id: root

    property var surfaces: []
    property string _duplicateSignature: ""
    readonly property var duplicateIds: {
        const seen = new Map();
        const duplicates = new Set();
        for (const surface of root.surfaces) {
            const monitor = root.monitorName(surface);
            // A surface whose screen is gone waits to be destroyed.
            if (!monitor)
                continue;
            for (const presentation of surface.presentations) {
                if (!presentation.presentationId)
                    continue;
                const key = monitor + ":" + presentation.presentationId;
                if (seen.has(key) && seen.get(key) !== surface)
                    duplicates.add(key);
                seen.set(key, surface);
            }
        }
        return [...duplicates];
    }

    // The surface with the bar and its panels on each monitor.
    readonly property var chromes: root.surfaces.filter(surface => surface.surfaceNamespace === "minishell-chrome")
    readonly property bool anyModalActive: root.surfaces.some(surface => surface.isModalSurface && surface.modalActive)
    readonly property bool modalBackdropRequested: {
        return root.surfaces.some(surface => surface.isModalSurface && surface.requestedOpen);
    }

    onDuplicateIdsChanged: {
        const signature = duplicateIds.join("|");
        if (signature === root._duplicateSignature)
            return;
        root._duplicateSignature = signature;
        if (signature)
            console.warn("Duplicate liquid presentation IDs: " + signature);
    }

    function registerSurface(surface: var): void {
        if (root.surfaces.indexOf(surface) >= 0)
            return;
        root.surfaces = root.surfaces.concat([surface]);
    }

    function unregisterSurface(surface: var): void {
        root.surfaces = root.surfaces.filter(candidate => candidate !== surface);
    }

    // See LiquidSurface.monitorName.
    function monitorName(surface: var): string {
        return surface?.monitorName ?? "";
    }

    function chromeFor(monitor: string): var {
        return root.chromes.find(surface => root.monitorName(surface) === monitor) ?? null;
    }

    function surfaceFor(screenName = ""): var {
        if (screenName) {
            return root.surfaces.find(surface => root.monitorName(surface) === screenName) ?? null;
        }

        const focusedName = Hyprland.focusedMonitor?.name ?? "";
        return root.surfaces.find(surface => root.monitorName(surface) === focusedName) ?? root.surfaces[0] ?? null;
    }

    function presentationLocation(presentationId: string, screenName = ""): var {
        const primary = root.surfaceFor(screenName);
        if (primary === null)
            return null;
        const monitor = root.monitorName(primary);
        for (const surface of root.surfaces) {
            if (root.monitorName(surface) !== monitor)
                continue;
            const target = surface.presentationById(presentationId);
            if (target !== null)
                return {
                    surface,
                    target
                };
        }
        return null;
    }

    function presentation(presentationId: string, screenName = ""): var {
        return root.presentationLocation(presentationId, screenName)?.target ?? null;
    }

    function modalActiveFor(monitor: string): bool {
        const onMonitor = surface => monitor !== "" && root.monitorName(surface) === monitor;
        return root.surfaces.some(surface => surface.isModalSurface && onMonitor(surface) && surface.modalActive);
    }

    function dismissModals(clickAway = false): void {
        for (const surface of root.surfaces) {
            if (surface.isModalSurface && (!clickAway || surface.dismissOnOutsideClick))
                surface.dismissPresentation();
        }
    }

    function findPresentationOrWarn(presentationId: string, screenName: string): var {
        const target = root.presentation(presentationId, screenName);
        if (target === null)
            console.warn("Liquid presentation not found: " + presentationId);
        return target;
    }

    function show(presentationId: string, screenName = ""): bool {
        const target = root.findPresentationOrWarn(presentationId, screenName);
        if (target === null)
            return false;
        if (target.liquidSurface?.isModalSurface)
            return target.liquidSurface.showPresentation(target);
        target.show();
        return true;
    }

    function hide(presentationId: string, screenName = ""): bool {
        const target = root.findPresentationOrWarn(presentationId, screenName);
        if (target === null)
            return false;
        if (target.liquidSurface?.isModalSurface)
            target.liquidSurface.hidePresentation(target);
        else
            target.hide();
        return true;
    }

    function toggle(presentationId: string, screenName = ""): bool {
        const target = root.findPresentationOrWarn(presentationId, screenName);
        if (target === null)
            return false;
        if (target.liquidSurface?.isModalSurface) {
            if (target.open || target.liquidSurface.pendingPresentation === target)
                target.liquidSurface.hidePresentation(target);
            else
                target.liquidSurface.showPresentation(target);
        } else {
            target.toggle();
        }
        return true;
    }

    function rectData(rectangle: rect): var {
        return {
            x: rectangle.x,
            y: rectangle.y,
            width: rectangle.width,
            height: rectangle.height
        };
    }

    function describe(presentationId: string, screenName = ""): string {
        const location = root.presentationLocation(presentationId, screenName);
        if (location === null)
            return "{}";
        const surface = location.surface;
        const target = location.target;
        const monitor = root.monitorName(surface);
        return JSON.stringify({
            id: target.presentationId,
            monitor,
            // Registration order of the routed surface, and how many are
            // registered for the monitor. One per window is expected.
            surfaceIndex: root.surfaces.indexOf(surface),
            surfacesOnMonitor: root.surfaces.filter(candidate => root.monitorName(candidate) === monitor).length,
            open: target.open,
            available: target.available,
            presented: target.presented,
            phase: target.phase,
            duration: target.duration,
            currentRect: root.rectData(target.currentRect),
            targetRect: root.rectData(target.targetRect),
            contentRect: root.rectData(target.contentRect),
            closedRect: root.rectData(target.closedRect),
            paintedShapeCount: surface.fieldShapes.length,
            inputRegionCount: surface.inputShapes.length,
            modal: surface.isModalSurface,
            modalInputActive: surface.fullScreenInput,
            modalHostActive: surface.isModalSurface && surface.modalActive,
            modalPending: surface.isModalSurface ? surface.pendingPresentation?.presentationId ?? "" : "",
            modalClosing: surface.isModalSurface ? surface.closingPresentation?.presentationId ?? "" : "",
            backdropOpacity: surface.isModalSurface ? surface.backdropOpacity : 0,
            dismissOnOutsideClick: surface.isModalSurface ? surface.dismissOnOutsideClick : false
        });
    }
}
