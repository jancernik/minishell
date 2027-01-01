// The lock screen, a program of its own beside the shell. modules/lock/lock.sh starts it.
//@ pragma DefaultEnv QSG_RHI_BACKEND=opengl
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DefaultEnv QSG_DISTANCEFIELD_ANTIALIASING=subpixel
import Quickshell
import qs.modules.lock

ShellRoot {
    // A lock that is replaced by a changed version of itself no longer takes a password.
    settings.watchFiles: false

    LockProgram {}
}
