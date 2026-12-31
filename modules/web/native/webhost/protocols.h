// Two small protocols Qt's compositor does not have: cursors by name, and a client
// asking to be shown.
#pragma once
#include "qwayland-server-cursor-shape-v1.h"
#include "qwayland-server-xdg-activation-v1.h"
#include <QtCore/QUuid>
#include <QtWaylandCompositor/QWaylandSurface>
#include <functional>

// The session draws a named cursor itself, so no picture has to be handed on.
class CursorShapes : public QtWaylandServer::wp_cursor_shape_manager_v1,
                     public QtWaylandServer::wp_cursor_shape_device_v1 {
public:
    CursorShapes(wl_display *display, std::function<void(wl_client *, Qt::CursorShape)> set)
        : wp_cursor_shape_manager_v1(display, 1), m_set(std::move(set)) {}

protected:
    using Manager = QtWaylandServer::wp_cursor_shape_manager_v1;
    using Device = QtWaylandServer::wp_cursor_shape_device_v1;
    void wp_cursor_shape_manager_v1_destroy(Manager::Resource *r) override { wl_resource_destroy(r->handle); }
    void wp_cursor_shape_manager_v1_get_pointer(Manager::Resource *r, uint32_t id, wl_resource *) override {
        Device::add(r->client(), id, 1);
    }
    void wp_cursor_shape_manager_v1_get_tablet_tool_v2(Manager::Resource *r, uint32_t id, wl_resource *) override {
        Device::add(r->client(), id, 1);
    }
    void wp_cursor_shape_device_v1_destroy(Device::Resource *r) override { wl_resource_destroy(r->handle); }
    void wp_cursor_shape_device_v1_set_shape(Device::Resource *r, uint32_t, uint32_t shape) override {
        m_set(r->client(), named(shape));
    }

private:
    static Qt::CursorShape named(uint32_t shape) {
        switch (shape) {
        case shape_help:
            return Qt::WhatsThisCursor;
        case shape_pointer:
            return Qt::PointingHandCursor;
        case shape_progress:
            return Qt::BusyCursor;
        case shape_wait:
            return Qt::WaitCursor;
        case shape_cell:
        case shape_crosshair:
            return Qt::CrossCursor;
        case shape_text:
        case shape_vertical_text:
            return Qt::IBeamCursor;
        case shape_alias:
            return Qt::DragLinkCursor;
        case shape_copy:
            return Qt::DragCopyCursor;
        case shape_move:
        case shape_all_scroll:
            return Qt::SizeAllCursor;
        case shape_no_drop:
        case shape_not_allowed:
            return Qt::ForbiddenCursor;
        case shape_grab:
            return Qt::OpenHandCursor;
        case shape_grabbing:
            return Qt::ClosedHandCursor;
        case shape_e_resize:
        case shape_w_resize:
        case shape_ew_resize:
            return Qt::SizeHorCursor;
        case shape_n_resize:
        case shape_s_resize:
        case shape_ns_resize:
            return Qt::SizeVerCursor;
        case shape_ne_resize:
        case shape_sw_resize:
        case shape_nesw_resize:
            return Qt::SizeBDiagCursor;
        case shape_nw_resize:
        case shape_se_resize:
        case shape_nwse_resize:
            return Qt::SizeFDiagCursor;
        case shape_col_resize:
            return Qt::SplitHCursor;
        case shape_row_resize:
            return Qt::SplitVCursor;
        default:
            return Qt::ArrowCursor;
        }
    }
    std::function<void(wl_client *, Qt::CursorShape)> m_set;
};

// A client asks for this when a notification of its own is clicked.
class Activation : public QtWaylandServer::xdg_activation_v1, public QtWaylandServer::xdg_activation_token_v1 {
public:
    Activation(wl_display *display, std::function<void(QWaylandSurface *)> activated)
        : xdg_activation_v1(display, 1), m_activated(std::move(activated)) {}

protected:
    using Manager = QtWaylandServer::xdg_activation_v1;
    using Token = QtWaylandServer::xdg_activation_token_v1;
    void xdg_activation_v1_destroy(Manager::Resource *r) override { wl_resource_destroy(r->handle); }
    void xdg_activation_v1_get_activation_token(Manager::Resource *r, uint32_t id) override {
        Token::add(r->client(), id, 1);
    }
    void xdg_activation_v1_activate(Manager::Resource *, const QString &, wl_resource *surface) override {
        m_activated(QWaylandSurface::fromResource(surface));
    }
    void xdg_activation_token_v1_commit(Token::Resource *r) override {
        send_done(r->handle, QUuid::createUuid().toString(QUuid::WithoutBraces));
    }
    void xdg_activation_token_v1_destroy(Token::Resource *r) override { wl_resource_destroy(r->handle); }

private:
    std::function<void(QWaylandSurface *)> m_activated;
};
