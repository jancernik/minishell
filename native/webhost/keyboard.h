// Passes the session's keyboard on to the nested screen as it is. Qt works out the held
// keys by itself, and loses count when the panel closes while a key is still down.
#pragma once
#include <QtCore/QSet>
#include <QtGui/QGuiApplication>
#include <QtGui/QKeyEvent>
#include <QtGui/qguiapplication_platform.h>
#include <QtGui/qpa/qwindowsysteminterface.h>
#include <QtWaylandCompositor/QWaylandKeyboard>
#include <QtWaylandCompositor/QWaylandSeat>
#include <QtWaylandCompositor/private/qwaylandkeyboard_p.h>
#include <sys/mman.h>
#include <unistd.h>
#include <utility>
#include <wayland-client-protocol.h>
#include <xkbcommon/xkbcommon.h>

class SessionKeyboard {
public:
    explicit SessionKeyboard(QWaylandSeat *seat) : m_seat(seat) {
        auto *session = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        if (!session || !session->seat()) return;
        m_keyboard = wl_seat_get_keyboard(session->seat());
        static const wl_keyboard_listener listener = {
            [](void *self, wl_keyboard *, uint format, int fd, uint size) {
                deliverKeys();
                static_cast<SessionKeyboard *>(self)->useKeymap(format, fd, size);
                close(fd);
            },
            [](void *, wl_keyboard *, uint, wl_surface *, wl_array *) {},
            [](void *self, wl_keyboard *, uint, wl_surface *) {
                deliverKeys();
                static_cast<SessionKeyboard *>(self)->letGo();
            },
            [](void *, wl_keyboard *, uint, uint, uint, uint) {},
            [](void *self, wl_keyboard *, uint, uint depressed, uint latched, uint locked, uint group) {
                deliverKeys();
                static_cast<SessionKeyboard *>(self)->hold(depressed, latched, locked, group);
            },
            [](void *self, wl_keyboard *, int rate, int delay) {
                auto *keyboard = static_cast<SessionKeyboard *>(self)->m_seat->keyboard();
                keyboard->setRepeatRate(rate);
                keyboard->setRepeatDelay(delay);
            },
        };
        wl_keyboard_add_listener(m_keyboard, &listener, this);
    }
    ~SessionKeyboard() {
        if (!m_keyboard) return;
        if (wl_keyboard_get_version(m_keyboard) >= WL_KEYBOARD_RELEASE_SINCE_VERSION)
            wl_keyboard_release(m_keyboard);
        else
            wl_keyboard_destroy(m_keyboard);
    }
    Q_DISABLE_COPY(SessionKeyboard)

    bool available() const { return m_keyboard; }

    void send(const QKeyEvent *event, QWaylandSurface *surface) {
        const uint code = event->nativeScanCode();
        // The page repeats a held key by itself.
        if (event->isAutoRepeat() || !code || !m_seat->setKeyboardFocus(surface)) return;
        const bool down = event->type() == QEvent::KeyPress;
        // A key that went down before the page had the keyboard is not its business.
        if (m_down.contains(code) == down) return;
        if (down)
            m_down.insert(code);
        else
            m_down.remove(code);
        priv()->sendKeyEvent(code, down);
    }

    // Releases every key the page still holds.
    void letGo() {
        auto *d = priv();
        for (uint code : std::exchange(m_down, {})) d->sendKeyEvent(code, WL_KEYBOARD_KEY_STATE_RELEASED);
        d->resetKeyboardState();
        hold(0, 0, d->modsLocked, d->group);
    }

private:
    // Qt reads the text of every key in the shell from the state kept here. Keys that
    // came before a change have to be read with the state they were typed in.
    static void deliverKeys() { QWindowSystemInterface::flushWindowSystemEvents(); }

    QWaylandKeyboardPrivate *priv() const { return QWaylandKeyboardPrivate::get(m_seat->keyboard()); }

    // Gives the pages the session's own layout, so no layout is configured twice.
    void useKeymap(uint format, int fd, uint size) {
        auto *d = priv();
        if (format != WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1 || !d->xkbContext()) return;
        void *text = mmap(nullptr, size, PROT_READ, MAP_PRIVATE, fd, 0);
        if (text == MAP_FAILED) return;
        xkb_keymap *keymap = xkb_keymap_new_from_string(d->xkbContext(), static_cast<const char *>(text),
                                                        XKB_KEYMAP_FORMAT_TEXT_V1, XKB_KEYMAP_COMPILE_NO_FLAGS);
        munmap(text, size);
        if (!keymap) return;
        letGo();
        d->pendingKeymap = false;
        d->scanCodesByQtKey.clear();
        // Qt maps the new layout without letting go of the last one.
        if (d->keymap_area && d->keymap_area != MAP_FAILED) munmap(d->keymap_area, d->keymap_size);
        d->createXKBState(keymap);
        xkb_keymap_unref(keymap);
        for (auto *resource : d->resourceMap()) d->send_keymap(resource->handle, format, d->keymap_fd, d->keymap_size);
        hold(d->modsDepressed, d->modsLatched, d->modsLocked, d->group);
    }

    // Qt adds each key to a state of its own, so that is set to the session's as well.
    void hold(uint depressed, uint latched, uint locked, uint group) {
        auto *d = priv();
        d->modsDepressed = depressed;
        d->modsLatched = latched;
        d->modsLocked = locked;
        d->group = group;
        if (d->xkbState()) xkb_state_update_mask(d->xkbState(), depressed, latched, locked, 0, 0, group);
        if (d->focusResource)
            d->send_modifiers(d->focusResource->handle, d->compositor()->nextSerial(), depressed, latched, locked,
                              group);
    }

    QSet<uint> m_down;
    QWaylandSeat *m_seat;
    wl_keyboard *m_keyboard = nullptr;
};
