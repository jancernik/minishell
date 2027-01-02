// A Wayland screen inside the shell. Browsers draw their pages on it, and the shell's
// panels show them. It reports the monitor's real frame times, shares the clipboard with
// the session and passes on the pages' mouse cursors.
#include "keyboard.h"
#include "pointer.h"
#include "protocols.h"
#include <QtCore/QDeadlineTimer>
#include <QtCore/QFile>
#include <QtCore/QMimeData>
#include <QtCore/QPointer>
#include <QtGui/QClipboard>
#include <QtGui/QCursor>
#include <QtGui/QGuiApplication>
#include <QtGui/QOpenGLContext>
#include <QtGui/QPainter>
#include <QtGui/QPixmap>
#include <QtGui/QScreen>
#include <QtGui/private/qopenglcontext_p.h>
#include <QtQml/QQmlExtensionPlugin>
#include <QtQml/QQmlListProperty>
#include <QtQml/qqml.h>
#include <QtQuick/QQuickItem>
#include <QtQuick/QQuickWindow>
#include <QtQuick/QSGNode>
#include <QtWaylandCompositor/QWaylandBufferRef>
#include <QtWaylandCompositor/QWaylandDrag>
#include <QtWaylandCompositor/QWaylandCompositorExtension>
#include <QtWaylandCompositor/QWaylandOutput>
#include <QtWaylandCompositor/QWaylandOutputMode>
#include <QtWaylandCompositor/QWaylandQuickCompositor>
#include <QtWaylandCompositor/QWaylandQuickItem>
#include <QtWaylandCompositor/QWaylandQuickShellSurfaceItem>
#include <QtWaylandCompositor/QWaylandSeat>
#include <QtWaylandCompositor/QWaylandSurface>
#include <QtWaylandCompositor/QWaylandView>
#include <QtWaylandCompositor/QWaylandViewporter>
#include <QtWaylandCompositor/QWaylandXdgShell>
#include <QtWaylandCompositor/private/qwaylandpresentationtime_p.h>
#include <QtWaylandCompositor/private/qwaylandsurface_p.h>
#include <QtWaylandCompositor/private/qwlclientbuffer_p.h>
#include <QtWaylandCompositor/private/qwldatadevicemanager_p.h>
#include <QtWaylandCompositor/private/qwldatasource_p.h>
#include <algorithm>
#include <atomic>
#include <csignal>
#include <cmath>
#include <ctime>
#include <memory>
#include <unistd.h>

// Marks what takeClipboard() handed over, which Qt then reports like a page's own copy.
static const QString handedOver = QStringLiteral("application/x-minishell-host");

static std::unique_ptr<QMimeData> copyOf(const QMimeData *from, const QStringList &formats) {
    auto copy = std::make_unique<QMimeData>();
    for (const QString &format : formats) copy->setData(format, from->data(format));
    return copy;
}

// What a page can use of the session's clipboard. Each format is read from the program
// that copied it, which the shell waits for, so there are few.
static QStringList usefulFormats(const QMimeData *data) {
    QStringList texts, pictures;
    for (const QString &format : data->formats()) {
        if (format.startsWith("text/plain") || format == "text/html" || format == "text/uri-list") texts << format;
        if (format == "image/png") pictures << format;
    }
    return texts.isEmpty() ? pictures : texts;
}

class WebHost : public QWaylandQuickCompositor {
    Q_OBJECT
    Q_PROPERTY(QQmlListProperty<QObject> data READ data)
    Q_PROPERTY(QWaylandOutput *output READ output NOTIFY outputChanged)
    Q_CLASSINFO("DefaultProperty", "data")
public:
    WebHost() {
        shareTextures();
        setRetainedSelectionEnabled(true);
        connect(this, &QWaylandCompositor::createdChanged, this, &WebHost::prepare);
    }

    ~WebHost() override { end(); }

    // Ends one browser, or all of them, and waits until they have written down what they
    // have, such as new logins. Closing its windows makes a browser do that, a signal
    // does not. They need their screen meanwhile. One without a window has nothing to save.
    Q_INVOKABLE void end(int process = 0) {
        if (!isCreated()) return;
        QSet<int> processes;
        for (const QWaylandSurface *surface : surfaces()) {
            const int owner = surface->client() ? int(surface->client()->processId()) : 0;
            if (owner == 0 || owner == getpid() || (process > 0 && owner != process)) continue;
            processes.insert(owner);
            auto *window = QWaylandXdgSurface::findIn(const_cast<QWaylandSurface *>(surface));
            if (window && window->toplevel()) window->toplevel()->sendClose();
        }
        if (process > 0 && !processes.contains(process) && runs(process)) {
            ::kill(process, SIGTERM);
            processes.insert(process);
        }
        const auto running = [&] { return std::any_of(processes.cbegin(), processes.cend(), &WebHost::runs); };
        waitWhile(running, 2000);
        for (const int browser : std::as_const(processes))
            if (runs(browser)) ::kill(browser, SIGTERM);
        waitWhile(running, 1000);
    }

    QQmlListProperty<QObject> data() { return {this, nullptr, &WebHost::append, nullptr, nullptr, nullptr}; }
    static void append(QQmlListProperty<QObject> *list, QObject *object) {
        auto *self = static_cast<WebHost *>(list->object);
        object->setParent(self);
        if (auto *extension = qobject_cast<QWaylandCompositorExtension *>(object))
            extension->setExtensionContainer(self);
    }

    // The one screen every page is on. It outlives the windows that show the pages,
    // because a browser ends when a screen it is about to use is gone.
    QWaylandOutput *output() const { return m_output; }

    // Runs the pages at the pace, size and scale of the monitor that shows `item`.
    Q_INVOKABLE bool showOn(QQuickItem *item) {
        QQuickWindow *window = item ? item->window() : nullptr;
        if (!m_output || !window || !window->screen()) return false;
        setScale(window->effectiveDevicePixelRatio());
        setMode(window->screen()->size() * m_output->scaleFactor(), qRound(window->screen()->refreshRate() * 1000));
        if (m_window == window) return true;

        if (m_window) {
            disconnect(m_window, nullptr, m_output, nullptr);
            disconnect(m_window, nullptr, m_time, nullptr);
            disconnect(m_window, nullptr, this, nullptr);
            m_window->removeEventFilter(this);
        }
        m_window = window;
        window->installEventFilter(this);
        connect(window, &QQuickWindow::activeFocusItemChanged, this, &WebHost::followFocus);
        followFocus();
        connect(window, &QQuickWindow::beforeSynchronizing, m_output, &QWaylandOutput::frameStarted,
                Qt::DirectConnection);
        connect(window, &QQuickWindow::afterRendering, m_output, &QWaylandOutput::sendFrameCallbacks,
                Qt::QueuedConnection);
        // The time is taken on the render thread, right after the frame went out.
        connect(
            window, &QQuickWindow::frameSwapped, m_time,
            [time = m_time, window = QPointer(window)] {
                timespec now;
                clock_gettime(CLOCK_MONOTONIC, &now);
                static std::atomic<quint64> count = 0;
                const quint64 n = ++count;
                QMetaObject::invokeMethod(
                    time,
                    [=] {
                        if (window && window->screen()) time->sendFeedback(window, n, now.tv_sec, now.tv_nsec);
                    },
                    Qt::QueuedConnection);
            },
            Qt::DirectConnection);
        return true;
    }

    // The process that owns a page. A browser can have more than one connection.
    Q_INVOKABLE int processOf(QWaylandSurface *surface) const {
        return surface && surface->client() ? int(surface->client()->processId()) : 0;
    }

    // A page's cursor is only shown over the items it is given to here.
    Q_INVOKABLE void giveCursorTo(QObject *object) {
        if (auto *item = qobject_cast<QWaylandQuickItem *>(object); item && !m_items.contains(item))
            m_items.append(item);
    }

    // Called before an item goes. Frames that still wait for it are then answered by the
    // window, where Qt would drop each with a warning.
    Q_INVOKABLE void release(QObject *object) {
        if (auto *item = qobject_cast<QWaylandQuickItem *>(object))
            disconnect(item, &QQuickItem::windowChanged, nullptr, nullptr);
    }

signals:
    void outputChanged();
    void activationRequested(QWaylandSurface *surface);

protected:
    QWaylandSeat *createSeat() override { return new HostSeat(this); }

    bool eventFilter(QObject *object, QEvent *event) override {
        if (event->type() == QEvent::KeyPress || event->type() == QEvent::KeyRelease) {
            auto *window = qobject_cast<QQuickWindow *>(object);
            auto *item = window ? qobject_cast<QWaylandQuickItem *>(window->activeFocusItem()) : nullptr;
            if (m_keyboard && m_keyboard->available() && item && item->surface() && item->inputEventsEnabled()) {
                m_keyboard->send(static_cast<QKeyEvent *>(event), item->surface());
                return true;
            }
        }
        if (m_dragging && object == m_window && drag(event)) return true;
        if (event->type() == QEvent::Wheel)
            if (auto *pointer = qobject_cast<HostPointer *>(QWaylandSeatPrivate::get(defaultSeat())->pointer.get()))
                pointer->prepare(static_cast<QWheelEvent *>(event));
        return QWaylandQuickCompositor::eventFilter(object, event);
    }

    void retainedSelectionReceived(QMimeData *data) override {
        if (data->hasFormat(handedOver)) return;
        m_given = copyOf(data, data->formats());
        m_given->setData(handedOver, "1");
        m_unread = false;
        m_own = true;
        QGuiApplication::clipboard()->setMimeData(copyOf(data, data->formats()).release());
        m_own = false;
    }

private:
    // Lets the windows of all monitors use the same textures. Qt keeps one texture for each
    // picture of a page, and drawing it in a window that does not share it overwrites
    // whatever that window has under its number. Only windows created later share.
    static void shareTextures() {
        if (QOpenGLContext::globalShareContext()) return;
        if (QQuickWindow::graphicsApi() != QSGRendererInterface::OpenGL) return;
        auto *context = new QOpenGLContext;
        if (context->create())
            qt_gl_set_global_share_context(context);
        else
            delete context;
    }

    // Whether a process still runs. One that ended stays listed until its parent asks.
    static bool runs(int process) {
        QFile file(QStringLiteral("/proc/%1/stat").arg(process));
        if (!file.open(QIODevice::ReadOnly)) return false;
        const QByteArray state = file.readAll();
        return state.mid(state.lastIndexOf(')') + 2, 1) != "Z";
    }

    // Keeps the screen going while `condition` holds, for so many milliseconds at most.
    template <typename Condition> void waitWhile(Condition &&condition, int milliseconds) {
        QDeadlineTimer patience(milliseconds);
        while (!patience.hasExpired() && condition()) {
            wl_display_flush_clients(display());
            wl_event_loop_dispatch(wl_display_get_event_loop(display()), 10);
        }
    }

    void prepare() {
        if (!isCreated() || m_output) return;
        m_output = new QWaylandOutput(this, nullptr);
        m_viewporter = new QWaylandViewporter(this);
        m_viewporter->setExtensionContainer(this);
        if (!m_viewporter->isInitialized()) m_viewporter->initialize();
        m_scale = std::make_unique<FractionalScale>(display());
        const QScreen *screen = QGuiApplication::primaryScreen();
        setScale(screen ? screen->devicePixelRatio() : 1);
        setMode(screen ? screen->size() * m_output->scaleFactor() : QSize(1920, 1080),
                screen ? qRound(screen->refreshRate() * 1000) : 60000);

        m_time = new QWaylandPresentationTime(this);
        m_time->setExtensionContainer(this);
        if (!m_time->isInitialized()) m_time->initialize();
        connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, [this] {
            if (m_own || QGuiApplication::clipboard()->ownsClipboard()) return;
            m_unread = true;
            offerClipboard();
        });
        connect(defaultSeat(), &QWaylandSeat::keyboardFocusChanged, this, &WebHost::offerClipboard);
        connect(defaultSeat(), &QWaylandSeat::cursorSurfaceRequested, this, &WebHost::setCursor);
        connect(defaultSeat()->drag(), &QWaylandDrag::dragStarted, this, [this] { m_dragging = true; });
        m_shapes = std::make_unique<CursorShapes>(display(), [this](wl_client *client, Qt::CursorShape shape) {
            m_cursorView.reset();
            m_cursorClient = client;
            give(QCursor(shape));
        });
        m_keyboard = std::make_unique<SessionKeyboard>(defaultSeat());
        m_activation = std::make_unique<Activation>(
            display(), [this](QWaylandSurface *surface) { emit activationRequested(surface); });
        emit outputChanged();
    }

    // A screen's own scale is a whole number, so the exact one goes its own way.
    void setScale(qreal scale) {
        m_output->setScaleFactor(std::max(1, int(std::ceil(scale))));
        m_scale->set(scale);
    }

    void setMode(QSize size, int rate) {
        const QWaylandOutputMode mode(size, rate);
        if (!mode.isValid() || m_output->currentMode() == mode) return;
        if (!m_output->modes().contains(mode)) m_output->addMode(mode, m_output->modes().isEmpty());
        m_output->setCurrentMode(mode);
    }

    // Hands the clipboard to the page with the keyboard. It is only read for a page, so
    // copying elsewhere never makes the shell wait.
    void offerClipboard() {
        const QWaylandSurface *page = defaultSeat()->keyboardFocus();
        auto *device = QWaylandSeatPrivate::get(defaultSeat())->dataDevice();
        // Qt expects every client to have asked for a clipboard.
        if (!page || !device || !device->resourceMap().contains(page->waylandClient())) return;
        if (m_unread) {
            m_unread = false;
            const QMimeData *data = QGuiApplication::clipboard()->mimeData();
            const QStringList formats = data ? usefulFormats(data) : QStringList();
            m_given.reset();
            if (formats.isEmpty()) return;
            m_given = copyOf(data, formats);
            m_given->setData(handedOver, "1");
        } else if (auto *source = QWaylandCompositorPrivate::get(this)->dataDeviceManager()->m_current_selection_source;
                   source && source->resource()->client() == page->waylandClient()) {
            return;
        }
        if (m_given) overrideSelection(m_given.get());
    }

    // The page that has the shell's keyboard focus has the nested screen's as well. When
    // something else takes it, the page must not wait for the end of a held key.
    void followFocus() {
        auto *item = m_window ? qobject_cast<QWaylandQuickItem *>(m_window->activeFocusItem()) : nullptr;
        if (item && item->surface() && item->inputEventsEnabled()) {
            defaultSeat()->setKeyboardFocus(item->surface());
            return;
        }
        if (m_keyboard) m_keyboard->letGo();
        defaultSeat()->setKeyboardFocus(nullptr);
    }

    QtWayland::DataDevice *dragDevice() const { return QWaylandSeatPrivate::get(defaultSeat())->dataDevice(); }

    // The item a drag started from has dropped it by now, unless that item has gone. Qt's
    // version of the protocol has no word for the end of a drag that was `dropped`, and a
    // page starts no other before it hears one.
    void endDrag(bool dropped) {
        if (defaultSeat()->drag()->origin()) defaultSeat()->drag()->drop();
        if (auto *source = dragDevice()->m_dragDataSource; source && dropped)
            wl_data_source_send_cancelled(source->resource()->handle);
    }

    // Follows something dragged out of a page, and returns whether `event` was its
    // movement. Qt's items look for the target on a screen that belongs to their window,
    // and there is none.
    bool drag(const QEvent *event) {
        QPointF place;
        switch (event->type()) {
        case QEvent::MouseMove:
            place = static_cast<const QMouseEvent *>(event)->position();
            break;
        case QEvent::TouchUpdate:
            place = static_cast<const QTouchEvent *>(event)->points().constFirst().position();
            break;
        case QEvent::MouseButtonPress:
        case QEvent::MouseButtonRelease:
        case QEvent::TouchEnd:
        case QEvent::TouchCancel:
            m_dragging = false;
            QMetaObject::invokeMethod(
                this, [this, dropped = dragDevice()->m_dragFocusResource != nullptr] { endDrag(dropped); },
                Qt::QueuedConnection);
            return false;
        default:
            return false;
        }
        m_items.removeAll(nullptr);
        // The browser's own windows come after the page they lie on.
        const auto over = std::find_if(m_items.crbegin(), m_items.crend(), [&](const auto &item) {
            return item->window() == m_window && item->isVisible() && item->surface() &&
                   item->contains(item->mapFromScene(place));
        });
        if (over == m_items.crend())
            defaultSeat()->drag()->dragMove(nullptr, {});
        else
            defaultSeat()->drag()->dragMove((*over)->surface(), (*over)->mapToSurface((*over)->mapFromScene(place)));
        return true;
    }

    void setCursor(QWaylandSurface *surface, int x, int y, QWaylandClient *client) {
        m_cursorSpot = QPoint(x, y);
        m_cursorClient = client ? client->client() : nullptr;
        if (surface && m_cursorView && m_cursorView->surface() == surface) return showCursor();
        m_cursorView.reset();
        if (!surface) return give(QCursor(Qt::BlankCursor));
        m_cursorView.reset(new QWaylandView);
        m_cursorView->setSurface(surface);
        connect(surface, &QWaylandSurface::redraw, this, &WebHost::showCursor, Qt::UniqueConnection);
        showCursor();
    }

    // Only a page's own picture comes this way. Graphics cards want cursors of a
    // fixed size, so it is put on a canvas of that size.
    void showCursor() {
        if (!m_cursorView || !m_cursorView->surface()) return;
        m_cursorView->advance();
        QWaylandBufferRef buffer = m_cursorView->currentBuffer();
        if (!buffer.hasBuffer() || !buffer.isSharedMemory()) return;
        const QImage picture = buffer.image();
        const int longest = std::max(picture.width(), picture.height());
        const int side = longest <= 64 ? 64 : longest <= 128 ? 128 : 256;
        QImage canvas(side, side, QImage::Format_ARGB32_Premultiplied);
        canvas.fill(Qt::transparent);
        QPainter(&canvas).drawImage(0, 0, picture);
        QPixmap pixmap = QPixmap::fromImage(canvas);
        const int width = m_cursorView->surface()->destinationSize().width();
        pixmap.setDevicePixelRatio(width > 0 ? qreal(picture.width()) / width : 1);
        give(QCursor(pixmap, m_cursorSpot.x(), m_cursorSpot.y()));
    }

    void give(const QCursor &cursor) {
        m_items.removeAll(nullptr);
        for (const auto &item : m_items)
            if (item->surface() && item->surface()->waylandClient() == m_cursorClient) item->setCursor(cursor);
    }

    QWaylandOutput *m_output = nullptr;
    QWaylandPresentationTime *m_time = nullptr;
    QWaylandViewporter *m_viewporter = nullptr;
    std::unique_ptr<FractionalScale> m_scale;
    QPointer<QQuickWindow> m_window;
    QList<QPointer<QWaylandQuickItem>> m_items;
    wl_client *m_cursorClient = nullptr;
    std::unique_ptr<CursorShapes> m_shapes;
    std::unique_ptr<Activation> m_activation;
    std::unique_ptr<SessionKeyboard> m_keyboard;
    std::unique_ptr<QWaylandView> m_cursorView;
    std::unique_ptr<QMimeData> m_given;
    QPoint m_cursorSpot;
    // Set while a page's copy goes to the session, which reports it back.
    bool m_own = false;
    // The session's clipboard holds something no page was given yet.
    bool m_unread = true;
    // Something is being dragged out of a page.
    bool m_dragging = false;
};

// Shows a browser's window. A browser that is resized cuts its picture out of a larger
// buffer, and later sends a buffer of the exact size with the same cut. Qt computes the
// new corners then, but only draws with them once they are marked as changed.
//
// Qt makes the item larger than the browser's window by the whole scale of the nested
// screen over the exact one of the monitor, and places menus in it alike. The item is
// scaled back by as much, so that all of it has the size the browser means.
class WebSurfaceItem : public QWaylandQuickShellSurfaceItem {
    Q_OBJECT
public:
    WebSurfaceItem() {
        setTransformOrigin(TopLeft);
        connect(this, &QWaylandQuickItem::outputChanged, this, &WebSurfaceItem::followOutput);
        connect(this, &QWaylandQuickItem::surfaceChanged, this, &WebSurfaceItem::followSurface);
        connect(this, &QWaylandQuickItem::bufferLockedChanged, this, &WebSurfaceItem::fit);
    }

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override {
        QWaylandQuickShellSurfaceItem::itemChange(change, value);
        if (change == ItemSceneChange || change == ItemDevicePixelRatioHasChanged) fit();
    }

    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *data) override {
        // The window this was last drawn in may have taken the texture with it.
        const QWaylandBufferRef buffer = view()->currentBuffer();
        if (!oldNode && buffer.hasBuffer()) buffer.buffer()->m_textureDirty = true;
        QSGNode *node = QWaylandQuickShellSurfaceItem::updatePaintNode(oldNode, data);
        if (node) node->markDirty(QSGNode::DirtyGeometry);
        return node;
    }

private:
    void followOutput() {
        disconnect(m_following);
        if (output()) m_following = connect(output(), &QWaylandOutput::scaleFactorChanged, this, &WebSurfaceItem::fit);
        fit();
    }

    void followSurface() {
        disconnect(m_sizing);
        if (surface())
            m_sizing = connect(surface(), &QWaylandSurface::destinationSizeChanged, this, &WebSurfaceItem::fit);
        fit();
    }

    // Qt rounds the size it gives the item, which would stretch the page by part of a pixel.
    void fit() {
        if (!output() || !window() || !surface()) return;
        const qreal exact = window()->effectiveDevicePixelRatio() / output()->scaleFactor();
        setScale(exact);
        if (!isBufferLocked()) setSize(QSizeF(surface()->destinationSize()) / exact);
    }

    QMetaObject::Connection m_following;
    QMetaObject::Connection m_sizing;
};

class WebHostPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        // Lets browsers hand over their frames in graphics memory.
        if (!qEnvironmentVariableIsSet("QT_WAYLAND_HARDWARE_INTEGRATION"))
            qputenv("QT_WAYLAND_HARDWARE_INTEGRATION", "linux-dmabuf-unstable-v1");
        qmlRegisterType<WebHost>(uri, 1, 0, "WebHost");
        qmlRegisterType<WebSurfaceItem>(uri, 1, 0, "WebSurfaceItem");
    }
};
#include "webhost.moc"
