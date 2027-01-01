#include "NativeLayerShell.h"

#include <QDebug>
#include <QGuiApplication>
#include <QMargins>
#include <QSize>
#include <cstdio>

#ifdef EDGEDECK_HAS_WLR_LAYER_SHELL

#define namespace wl_namespace
#include "wlr-layer-shell-unstable-v1-client-protocol.h"
#undef namespace

extern "C" {
// Referenced by the generated zwlr_layer_surface_v1_requests table for get_popup (unused here).
extern const struct wl_interface xdg_popup_interface;
const struct wl_interface xdg_popup_interface = {
    "xdg_popup", 1, 0, nullptr, 0, nullptr
};
}

#include <QtWaylandClient/private/qwaylanddisplay_p.h>
#include <QtWaylandClient/private/qwaylandscreen_p.h>
#include <QtWaylandClient/private/qwaylandshellintegration_p.h>
#include <QtWaylandClient/private/qwaylandshellsurface_p.h>
#include <QtWaylandClient/private/qwaylandwindow_p.h>

#include <algorithm>

namespace {

using QtWaylandClient::QWaylandDisplay;
using QtWaylandClient::QWaylandScreen;
using QtWaylandClient::QWaylandShellIntegration;
using QtWaylandClient::QWaylandShellSurface;
using QtWaylandClient::QWaylandWindow;

class EdgeLayerShellSurface : public QWaylandShellSurface {
public:
    EdgeLayerShellSurface(zwlr_layer_shell_v1 *shell, uint32_t shellVersion, QWaylandWindow *window)
        : QWaylandShellSurface(window)
        , m_shellVersion(shellVersion)
    {
        QWindow *qwin = window->window();
        const int layer = qwin ? qwin->property("_edLayerShellLayer").toInt() : 2;
        const int kbFocus = qwin ? qwin->property("_edLayerShellKeyboardFocus").toInt() : 0;
        const int exclusiveZone = qwin && qwin->property("_edLayerShellExclusiveZone").isValid()
            ? qwin->property("_edLayerShellExclusiveZone").toInt()
            : -1;
        const QString ns = (qwin && !qwin->property("_edLayerShellNamespace").toString().isEmpty())
            ? qwin->property("_edLayerShellNamespace").toString()
            : QStringLiteral("edgedeck-deck");

        const QString wantedScreenName = qwin ? qwin->property("_edLayerShellScreenName").toString() : QString();
        wl_output *wlOut = nullptr;
        QString targetName = QStringLiteral("<null>");
        if (!wantedScreenName.isEmpty()) {
            for (QScreen *s : QGuiApplication::screens()) {
                if (s && s->name() == wantedScreenName) {
                    if (auto *ws = dynamic_cast<QWaylandScreen *>(s->handle())) {
                        wlOut = ws->output();
                        targetName = s->name();
                    }
                    break;
                }
            }
        }
        if (!wlOut) {
            QScreen *targetScreen = qwin ? qwin->screen() : nullptr;
            if (targetScreen) {
                targetName = targetScreen->name();
                if (auto *ws = dynamic_cast<QWaylandScreen *>(targetScreen->handle())) {
                    wlOut = ws->output();
                }
            }
        }
        if (!wlOut) {
            if (QWaylandScreen *wScreen = window->waylandScreen()) {
                wlOut = wScreen->output();
                targetName = wScreen->name();
            }
        }

        const uint32_t clampedLayer = static_cast<uint32_t>(std::clamp(layer, 0, 3));
        const QByteArray nsUtf8 = ns.toUtf8();
        m_surface = zwlr_layer_shell_v1_get_layer_surface(
            shell,
            window->wlSurface(),
            wlOut,
            clampedLayer,
            nsUtf8.constData()
        );
        if (!m_surface) {
            qWarning() << "[EdgeDeck Wayland] zwlr_layer_shell_v1_get_layer_surface failed";
            return;
        }

        zwlr_layer_surface_v1_add_listener(m_surface, &s_listener, this);
        zwlr_layer_surface_v1_set_anchor(
            m_surface,
            ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP
                | ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM
                | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT
                | ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT
        );
        zwlr_layer_surface_v1_set_size(m_surface, 0, 0);
        zwlr_layer_surface_v1_set_margin(m_surface, 0, 0, 0, 0);
        zwlr_layer_surface_v1_set_exclusive_zone(m_surface, exclusiveZone);

        // Map WlrKeyboardFocus enum (None=0, OnDemand=1, Exclusive=2) to zwlr_layer_shell_v1
        // protocol constants (NONE=0, EXCLUSIVE=1, ON_DEMAND=2 — note 1 and 2 are swapped!).
        uint32_t kbMode = ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_NONE;
        if (kbFocus == 1 && m_shellVersion >= 4) {
            kbMode = ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_ON_DEMAND;
        } else if (kbFocus == 2) {
            kbMode = ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_EXCLUSIVE;
        }
        zwlr_layer_surface_v1_set_keyboard_interactivity(m_surface, kbMode);
        std::fprintf(stderr, "[EdgeDeck Wayland] createShellSurface screen=%s output=%p layer=%u kb=%u\n",
            targetName.toUtf8().constData(), static_cast<void *>(wlOut), clampedLayer, kbMode);
        std::fflush(stderr);
    }

    ~EdgeLayerShellSurface() override {
        if (m_surface) {
            zwlr_layer_surface_v1_destroy(m_surface);
            m_surface = nullptr;
        }
    }

    bool isExposed() const override {
        return m_configured;
    }

    void applyConfigure() override {
        if (m_pendingSize.isValid() && !m_pendingSize.isEmpty()) {
            resizeFromApplyConfigure(m_pendingSize);
        }
        if (window()) {
            window()->updateExposure();
        }
    }

private:
    static void handleConfigure(void *data, zwlr_layer_surface_v1 *surface, uint32_t serial, uint32_t width, uint32_t height) {
        auto *self = static_cast<EdgeLayerShellSurface *>(data);
        if (!self) return;
        std::fprintf(stderr, "[EdgeDeck Wayland] configure %ux%u serial=%u\n", width, height, serial);
        std::fflush(stderr);
        zwlr_layer_surface_v1_ack_configure(surface, serial);
        if (width > 0 && height > 0) {
            self->m_pendingSize = QSize(static_cast<int>(width), static_cast<int>(height));
        } else if (self->window() && self->window()->screen()) {
            self->m_pendingSize = self->window()->screen()->geometry().size();
        }
        self->m_configured = true;
        self->applyConfigureWhenPossible();
    }

    static void handleClosed(void *data, zwlr_layer_surface_v1 *) {
        std::fprintf(stderr, "[EdgeDeck Wayland] layer surface closed by compositor\n");
        std::fflush(stderr);
        auto *self = static_cast<EdgeLayerShellSurface *>(data);
        if (self && self->window() && self->window()->window()) {
            self->window()->window()->close();
        }
    }

    static constexpr zwlr_layer_surface_v1_listener s_listener = {
        &EdgeLayerShellSurface::handleConfigure,
        &EdgeLayerShellSurface::handleClosed,
    };

    zwlr_layer_surface_v1 *m_surface = nullptr;
    uint32_t m_shellVersion = 1;
    QSize m_pendingSize;
    bool m_configured = false;
};

class EdgeLayerShellIntegration : public QWaylandShellIntegration {
public:
    EdgeLayerShellIntegration() = default;
    ~EdgeLayerShellIntegration() override {
        if (m_display) {
            m_display->removeListener(&EdgeLayerShellIntegration::registryHandler, this);
        }
        if (m_layerShell) {
            if (m_version >= 3) {
                zwlr_layer_shell_v1_destroy(m_layerShell);
            } else {
                wl_proxy_destroy(reinterpret_cast<wl_proxy *>(m_layerShell));
            }
            m_layerShell = nullptr;
        }
    }

    bool initialize(QWaylandDisplay *display) override {
        if (!display) return false;
        m_display = display;
        for (const auto &g : display->globals()) {
            if (g.interface == QStringLiteral("zwlr_layer_shell_v1")) {
                bindGlobal(g.registry, g.id, g.version);
                break;
            }
        }
        display->addRegistryListener(&EdgeLayerShellIntegration::registryHandler, this);
        return m_layerShell != nullptr;
    }

    bool isReady() const { return m_layerShell != nullptr; }

    QWaylandShellSurface *createShellSurface(QWaylandWindow *window) override {
        if (!m_layerShell || !window) return nullptr;
        return new EdgeLayerShellSurface(m_layerShell, m_version, window);
    }

private:
    static void registryHandler(void *data, wl_registry *registry, uint32_t id, const QString &interface, uint32_t version) {
        auto *self = static_cast<EdgeLayerShellIntegration *>(data);
        if (self && !self->m_layerShell && interface == QStringLiteral("zwlr_layer_shell_v1")) {
            self->bindGlobal(registry, id, version);
        }
    }

    void bindGlobal(wl_registry *registry, uint32_t id, uint32_t version) {
        if (!registry) return;
        m_version = std::min<uint32_t>(version, 4);
        m_layerShell = static_cast<zwlr_layer_shell_v1 *>(
            wl_registry_bind(registry, id, &zwlr_layer_shell_v1_interface, m_version)
        );
    }

    QWaylandDisplay *m_display = nullptr;
    zwlr_layer_shell_v1 *m_layerShell = nullptr;
    uint32_t m_version = 1;
};

EdgeLayerShellIntegration *sharedIntegration(QWaylandDisplay *display) {
    static EdgeLayerShellIntegration *s_instance = nullptr;
    if (!s_instance && display) {
        auto *inst = new EdgeLayerShellIntegration();
        if (inst->initialize(display)) {
            s_instance = inst;
        } else {
            delete inst;
        }
    }
    return s_instance;
}

} // namespace

namespace NativeLayerShell {

bool attachFullscreenDeckWindow(
    QWindow *win,
    QScreen *screen,
    int layer,
    int keyboardFocus,
    int exclusiveZone,
    const QString &ns
) {
    if (!win || !screen) return false;
    if (!QGuiApplication::platformName().startsWith(QStringLiteral("wayland"), Qt::CaseInsensitive)) {
        return false;
    }

    win->setProperty("_edLayerShellScreenName", screen->name());
    win->setProperty("_edLayerShellLayer", layer);
    win->setProperty("_edLayerShellKeyboardFocus", keyboardFocus);
    win->setProperty("_edLayerShellExclusiveZone", exclusiveZone);
    win->setProperty("_edLayerShellNamespace", ns);

    if (win->isVisible()) {
        win->hide();
    }
    win->setScreen(screen);
    if (!win->handle()) {
        win->create();
    }
    auto *wWin = dynamic_cast<QWaylandWindow *>(win->handle());
    if (!wWin) {
        return false;
    }
    EdgeLayerShellIntegration *integration = sharedIntegration(wWin->display());
    if (!integration || !integration->isReady()) {
        return false;
    }
    wWin->setShellIntegration(integration);
    win->setGeometry(screen->geometry());
    std::fprintf(stderr, "[EdgeDeck Wayland] wlr-layer-shell actif sur %s (layer=%d keyboardFocus=%d exclusiveZone=%d)\n",
        screen->name().toUtf8().constData(), layer, keyboardFocus, exclusiveZone);
    std::fflush(stderr);
    return true;
}

} // namespace NativeLayerShell

#else

namespace NativeLayerShell {

bool attachFullscreenDeckWindow(QWindow *, QScreen *, int, int, int, const QString &) {
    return false;
}

} // namespace NativeLayerShell

#endif
