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
#include <QtGui/QPainter>
#include <QtGui/QPixmap>
#include <QtGui/QScreen>
#include <QtQml/QQmlExtensionPlugin>
#include <QtQml/QQmlListProperty>
#include <QtQml/qqml.h>
#include <QtQuick/QQuickItem>
#include <QtQuick/QQuickWindow>
#include <QtQuick/QSGNode>
#include <QtWaylandCompositor/QWaylandBufferRef>
#include <QtWaylandCompositor/QWaylandCompositorExtension>
#include <QtWaylandCompositor/QWaylandOutput>
#include <QtWaylandCompositor/QWaylandOutputMode>
#include <QtWaylandCompositor/QWaylandQuickCompositor>
#include <QtWaylandCompositor/QWaylandQuickItem>
#include <QtWaylandCompositor/QWaylandQuickShellSurfaceItem>
#include <QtWaylandCompositor/QWaylandSeat>
#include <QtWaylandCompositor/QWaylandSurface>
#include <QtWaylandCompositor/QWaylandView>
#include <QtWaylandCompositor/QWaylandXdgShell>
#include <QtWaylandCompositor/private/qwaylandpresentationtime_p.h>
#include <QtWaylandCompositor/private/qwaylandsurface_p.h>
#include <algorithm>
#include <atomic>
#include <csignal>
#include <cmath>
#include <ctime>
#include <memory>
#include <unistd.h>

// Marks what takeClipboard() handed over, which Qt then reports like a page's own copy.
static const QString handedOver = QStringLiteral("application/x-minishell-host");

static QMimeData *copyOf(const QMimeData *from) {
    auto *copy = new QMimeData;
    for (const QString &format : from->formats()) copy->setData(format, from->data(format));
    return copy;
}

class WebHost : public QWaylandQuickCompositor {
    Q_OBJECT
    Q_PROPERTY(QQmlListProperty<QObject> data READ data)
    Q_PROPERTY(QWaylandOutput *output READ output NOTIFY outputChanged)
    Q_CLASSINFO("DefaultProperty", "data")
public:
    WebHost() {
        setRetainedSelectionEnabled(true);
        connect(this, &QWaylandCompositor::createdChanged, this, &WebHost::prepare);
    }

    ~WebHost() override { end(); }

    // Ends one browser, or all of them, and waits until they have written down what they
    // have, such as new logins. Closing its windows makes a browser do that, a signal
    // does not. They need their screen meanwhile.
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
        const int scale = std::max(1, int(std::ceil(window->effectiveDevicePixelRatio())));
        m_output->setScaleFactor(scale);
        setMode(window->screen()->size() * scale, qRound(window->screen()->refreshRate() * 1000));
        if (m_window == window) return true;

        if (m_window) {
            disconnect(m_window, nullptr, m_output, nullptr);
            disconnect(m_window, nullptr, m_time, nullptr);
            m_window->removeEventFilter(this);
        }
        m_window = window;
        window->installEventFilter(this);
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
        if (event->type() == QEvent::Wheel)
            if (auto *pointer = qobject_cast<HostPointer *>(QWaylandSeatPrivate::get(defaultSeat())->pointer.get()))
                pointer->prepare(static_cast<QWheelEvent *>(event));
        return QWaylandQuickCompositor::eventFilter(object, event);
    }

    void retainedSelectionReceived(QMimeData *data) override {
        if (data->hasFormat(handedOver)) return;
        m_own = true;
        QGuiApplication::clipboard()->setMimeData(copyOf(data));
        m_own = false;
    }

private:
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
        const QScreen *screen = QGuiApplication::primaryScreen();
        setMode(screen ? screen->size() * std::ceil(screen->devicePixelRatio()) : QSize(1920, 1080),
                screen ? qRound(screen->refreshRate() * 1000) : 60000);

        m_time = new QWaylandPresentationTime(this);
        m_time->setExtensionContainer(this);
        if (!m_time->isInitialized()) m_time->initialize();
        connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, &WebHost::takeClipboard);
        takeClipboard();
        connect(defaultSeat(), &QWaylandSeat::cursorSurfaceRequested, this, &WebHost::setCursor);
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

    void setMode(QSize size, int rate) {
        const QWaylandOutputMode mode(size, rate);
        if (!mode.isValid() || m_output->currentMode() == mode) return;
        if (!m_output->modes().contains(mode)) m_output->addMode(mode, m_output->modes().isEmpty());
        m_output->setCurrentMode(mode);
    }

    void takeClipboard() {
        const QMimeData *data = QGuiApplication::clipboard()->mimeData();
        if (m_own || QGuiApplication::clipboard()->ownsClipboard()) return;
        if (!data || data->formats().isEmpty()) return;
        std::unique_ptr<QMimeData> given(copyOf(data));
        given->setData(handedOver, "1");
        overrideSelection(given.get());
        m_given = std::move(given);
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
        pixmap.setDevicePixelRatio(m_cursorView->surface()->bufferScale());
        give(QCursor(pixmap, m_cursorSpot.x(), m_cursorSpot.y()));
    }

    void give(const QCursor &cursor) {
        m_items.removeAll(nullptr);
        for (const auto &item : m_items)
            if (item->surface() && item->surface()->waylandClient() == m_cursorClient) item->setCursor(cursor);
    }

    QWaylandOutput *m_output = nullptr;
    QWaylandPresentationTime *m_time = nullptr;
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
};

// Shows a browser's window. A browser that is resized cuts its picture out of a larger
// buffer, and later sends a buffer of the exact size with the same cut. Qt computes the
// new corners then, but only draws with them once they are marked as changed.
class WebSurfaceItem : public QWaylandQuickShellSurfaceItem {
    Q_OBJECT
protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *data) override {
        QSGNode *node = QWaylandQuickShellSurfaceItem::updatePaintNode(oldNode, data);
        if (node) node->markDirty(QSGNode::DirtyGeometry);
        return node;
    }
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
