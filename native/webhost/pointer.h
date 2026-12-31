// A mouse for the nested screen. Qt's own speaks version 4 of the protocol, which
// has no end to a group of events, and browsers wait for that before they scroll.
#pragma once
#include <QtCore/QPointer>
#include <QtGui/QWheelEvent>
#include <QtWaylandCompositor/QWaylandClient>
#include <QtWaylandCompositor/QWaylandCompositor>
#include <QtWaylandCompositor/QWaylandPointer>
#include <QtWaylandCompositor/QWaylandDrag>
#include <QtWaylandCompositor/QWaylandKeyboard>
#include <QtWaylandCompositor/QWaylandKeymap>
#include <QtWaylandCompositor/QWaylandSeat>
#include <QtWaylandCompositor/QWaylandTouch>
#include <QtWaylandCompositor/private/qwldatadevice_p.h>
#include <QtWaylandCompositor/private/qwaylandcompositor_p.h>
#include <QtWaylandCompositor/private/qwaylandpointer_p.h>
#include <QtWaylandCompositor/private/qwaylandseat_p.h>
#include <wayland-server-protocol.h>

class HostPointer : public QWaylandPointer {
    Q_OBJECT
public:
    HostPointer(QWaylandSeat *seat) : QWaylandPointer(seat) {
        // Entering and leaving a surface are groups of their own.
        connect(seat, &QWaylandSeat::mouseFocusChanged, this, [this] { frame(true); }, Qt::QueuedConnection);
    }
    uint sendMousePressEvent(Qt::MouseButton button) override {
        const uint n = QWaylandPointer::sendMousePressEvent(button);
        frame();
        return n;
    }
    uint sendMouseReleaseEvent(Qt::MouseButton button) override {
        const uint n = QWaylandPointer::sendMouseReleaseEvent(button);
        frame();
        return n;
    }
    void sendMouseMoveEvent(QWaylandView *view, const QPointF &local, const QPointF &space) override {
        QWaylandPointer::sendMouseMoveEvent(view, local, space);
        frame();
    }

    // What the session's wheel event says beyond a whole number of degrees.
    void prepare(const QWheelEvent *event) {
        m_touchpad = event->phase() != Qt::NoScrollPhase && event->hasPixelDelta();
        m_pixels = event->pixelDelta();
        if (event->phase() == Qt::ScrollEnd)
            each([this](wl_resource *r, int version) {
                if (version < 5) return;
                wl_pointer_send_axis_source(r, WL_POINTER_AXIS_SOURCE_FINGER);
                for (uint axis : {0u, 1u}) wl_pointer_send_axis_stop(r, now(), axis);
                wl_pointer_send_frame(r);
            });
    }

    void sendMouseWheelEvent(Qt::Orientation orientation, int delta) override {
        const bool across = orientation == Qt::Horizontal;
        const uint axis = across ? WL_POINTER_AXIS_HORIZONTAL_SCROLL : WL_POINTER_AXIS_VERTICAL_SCROLL;
        const double pixels = across ? m_pixels.x() : m_pixels.y();
        const double value = m_touchpad ? -pixels : -delta / 8.0;
        each([&](wl_resource *r, int version) {
            if (version >= 5)
                wl_pointer_send_axis_source(r,
                                            m_touchpad ? WL_POINTER_AXIS_SOURCE_FINGER : WL_POINTER_AXIS_SOURCE_WHEEL);
            if (!m_touchpad && version >= 8)
                wl_pointer_send_axis_value120(r, axis, -delta);
            else if (!m_touchpad && version >= 5 && delta % 120 == 0)
                wl_pointer_send_axis_discrete(r, axis, -delta / 120);
            wl_pointer_send_axis(r, now(), axis, wl_fixed_from_double(value));
            if (version >= 5) wl_pointer_send_frame(r);
        });
    }

private:
    uint now() const { return compositor()->currentTimeMsecs(); }
    QWaylandCompositor *compositor() const { return seat()->compositor(); }
    template <typename F> void each(F &&send, bool all = false) {
        auto *d = static_cast<QWaylandPointerPrivate *>(QObjectPrivate::get(this));
        auto *focus = seat()->mouseFocus() ? seat()->mouseFocus()->surface() : nullptr;
        if (!all && !focus) return;
        for (auto *resource : all ? d->resourceMap().values() : d->resourceMap().values(focus->waylandClient()))
            send(resource->handle, wl_resource_get_version(resource->handle));
    }
    void frame(bool all = false) {
        each(
            [](wl_resource *r, int version) {
                if (version >= 5) wl_pointer_send_frame(r);
            },
            all);
    }

    bool m_touchpad = false;
    QPoint m_pixels;
};

class HostSeat : public QWaylandSeat {
    Q_OBJECT
public:
    HostSeat(QWaylandCompositor *compositor) : QWaylandSeat(compositor) {}
    void initialize() override {
        auto *d = QWaylandSeatPrivate::get(this);
        d->init(compositor()->display(), 8);
        auto *c = QWaylandCompositorPrivate::get(compositor());
        d->pointer.reset(new HostPointer(this));
        d->touch.reset(c->callCreateTouchDevice(this));
        d->keyboard.reset(c->callCreateKeyboardDevice(this));
        d->isInitialized = true;
    }
};
