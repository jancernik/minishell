import QtWayland.Compositor.XdgShell
import MinishellWebHost

// The Wayland screen inside the shell that browsers draw web panels on. It needs the
// compiled module in native/, so WebPanels creates it only when that is built.
// Qt's type information leaves out the template classes that its extensions derive from.
// qmllint disable import unresolved-type
WebHost {
    id: root

    // A browser opened a window. It becomes a page or a window over one.
    signal windowOpened(var toplevel, var surface)

    // Only the panel decides how large a page is, also one that is fullscreen.
    function resize(surface: var, size: size, fullscreen: bool, active: bool): void {
        const states = [fullscreen ? XdgToplevel.FullscreenState : XdgToplevel.MaximizedState];
        if (active)
            states.push(XdgToplevel.ActivatedState);
        surface.toplevel.sendConfigure(size, states);
    }

    // A window over a page has the size it wants. 0 leaves it the choice.
    function resizeWindow(surface: var, size: size): void {
        surface.toplevel.sendConfigure(size, [XdgToplevel.ActivatedState]);
    }

    function closePopups(): void {
        shell.closeAllPopups();
    }

    // The panel is the frame, so the browser draws none.
    XdgDecorationManagerV1 {
        preferredMode: XdgToplevel.ServerSideDecoration
    }

    XdgShell {
        id: shell
        onToplevelCreated: (toplevel, surface) => root.windowOpened(toplevel, surface)
    }
}
