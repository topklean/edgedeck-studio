#include "PipewirePeakMonitor.h"

#include <QVariantMap>
#include <algorithm>
#include <cmath>
#include <mutex>

#ifdef EDGEDECK_HAS_PIPEWIRE
#include <spa/param/audio/format-utils.h>
#include <spa/pod/builder.h>

namespace {

class PipewireLoopHost {
public:
    static PipewireLoopHost &instance() {
        static PipewireLoopHost host;
        return host;
    }

    pw_thread_loop *loop() {
        std::lock_guard<std::mutex> guard(m_mutex);
        if (!m_initialized) {
            m_initialized = true;
            pw_init(nullptr, nullptr);
            m_loop = pw_thread_loop_new("edgedeck-peaks", nullptr);
            if (m_loop && pw_thread_loop_start(m_loop) < 0) {
                pw_thread_loop_destroy(m_loop);
                m_loop = nullptr;
            }
        }
        return m_loop;
    }

    ~PipewireLoopHost() {
        if (m_loop) {
            pw_thread_loop_stop(m_loop);
            pw_thread_loop_destroy(m_loop);
            m_loop = nullptr;
        }
    }

private:
    PipewireLoopHost() = default;
    std::mutex m_mutex;
    bool m_initialized = false;
    pw_thread_loop *m_loop = nullptr;
};

static const pw_stream_events kStreamEvents = []() {
    pw_stream_events ev{};
    ev.version = PW_VERSION_STREAM_EVENTS;
    ev.state_changed = &NativePwPeakMonitor::onStateChanged;
    ev.process = &NativePwPeakMonitor::onProcess;
    return ev;
}();

} // namespace
#endif

NativePwPeakMonitor::NativePwPeakMonitor(QObject *parent)
    : QObject(parent)
    , m_channels{1, 2} // PwAudioChannel.FrontLeft = 1, FrontRight = 2
    , m_peaks{0.0, 0.0}
{
    m_uiTimer.setInterval(33); // ~30 fps smooth VU meter updates
    connect(&m_uiTimer, &QTimer::timeout, this, &NativePwPeakMonitor::onUiTick);

    // Defer PipeWire stream creation past the 230 ms page-slide animation so
    // swiping onto an AudioMixer page never stalls the UI thread.
    m_connectTimer.setSingleShot(true);
    m_connectTimer.setInterval(260);
    connect(&m_connectTimer, &QTimer::timeout, this, [this]() {
        if (m_enabled && !m_pendingTarget.isEmpty()) {
            startStream(m_pendingTarget, m_pendingCaptureSink);
        }
    });

    // Also defer teardown past the page-slide animation so swiping away from an
    // AudioMixer page never acquires the PipeWire loop lock mid-transition.
    m_disconnectTimer.setSingleShot(true);
    m_disconnectTimer.setInterval(260);
    connect(&m_disconnectTimer, &QTimer::timeout, this, [this]() {
        if (!m_enabled) {
            stopStream();
        }
    });
}

NativePwPeakMonitor::~NativePwPeakMonitor() {
    stopStream();
}

void NativePwPeakMonitor::setNode(const QVariant &node) {
    if (m_node == node) {
        return;
    }
    m_node = node;
    emit nodeChanged();
    updateStream();
}

void NativePwPeakMonitor::setEnabled(bool enabled) {
    if (m_enabled == enabled) {
        return;
    }
    m_enabled = enabled;
    emit enabledChanged();
    updateStream();
}

void NativePwPeakMonitor::updateStream() {
    QObject *nodeObj = m_node.value<QObject *>();
    if (!m_enabled || !nodeObj) {
        m_connectTimer.stop();
        m_pendingTarget.clear();
        m_uiTimer.stop();
        if (m_active && !m_disconnectTimer.isActive()) {
            m_disconnectTimer.start();
        }
        return;
    }

    m_disconnectTimer.stop();
    const QString nodeName = nodeObj->property("name").toString().trimmed();
    const bool isSink = nodeObj->property("isSink").toBool();
    const bool isStream = nodeObj->property("isStream").toBool();
    const QVariantMap props = nodeObj->property("properties").toMap();
    const QString serial = props.value(QStringLiteral("object.serial")).toString().trimmed();

    QString target = (isStream && !serial.isEmpty()) ? serial : nodeName;
    if (target.isEmpty()) {
        stopStream();
        return;
    }
    const bool captureSink = isSink && !isStream;

    if (target == m_currentTarget && captureSink == m_currentCaptureSink && m_active) {
        if (!m_uiTimer.isActive()) m_uiTimer.start();
        return;
    }
    stopStream();
    m_pendingTarget = target;
    m_pendingCaptureSink = captureSink;
    m_connectTimer.start();
}

void NativePwPeakMonitor::startStream(const QString &targetObject, bool captureSink) {
#ifdef EDGEDECK_HAS_PIPEWIRE
    pw_thread_loop *loop = PipewireLoopHost::instance().loop();
    if (!loop) {
        return;
    }

    m_currentTarget = targetObject;
    m_currentCaptureSink = captureSink;
    m_rtPeakL.store(0.0f, std::memory_order_relaxed);
    m_rtPeakR.store(0.0f, std::memory_order_relaxed);
    m_rtStreaming.store(false, std::memory_order_relaxed);

    pw_thread_loop_lock(loop);

    pw_properties *props = pw_properties_new(
        PW_KEY_MEDIA_TYPE, "Audio",
        PW_KEY_MEDIA_CATEGORY, "Monitor",
        PW_KEY_MEDIA_ROLE, "DSP",
        PW_KEY_APP_NAME, "Quickshell Peak Detect",
        PW_KEY_MEDIA_NAME, "Peak detect",
        PW_KEY_NODE_NAME, "quickshell-peak-monitor",
        "stream.monitor", "true",
        PW_KEY_NODE_PASSIVE, "true",
        nullptr
    );
    const QByteArray targetUtf8 = targetObject.toUtf8();
    pw_properties_set(props, PW_KEY_TARGET_OBJECT, targetUtf8.constData());
    if (captureSink) {
        pw_properties_set(props, PW_KEY_STREAM_CAPTURE_SINK, "true");
    }

    m_stream = pw_stream_new_simple(
        pw_thread_loop_get_loop(loop),
        "edgedeck-peak-monitor",
        props,
        &kStreamEvents,
        this
    );

    if (m_stream) {
        uint8_t buffer[1024];
        spa_pod_builder b = SPA_POD_BUILDER_INIT(buffer, sizeof(buffer));
        spa_audio_info_raw info{};
        info.format = SPA_AUDIO_FORMAT_F32;
        info.channels = 2;
        info.rate = 48000;
        info.position[0] = SPA_AUDIO_CHANNEL_FL;
        info.position[1] = SPA_AUDIO_CHANNEL_FR;

        const spa_pod *params[1];
        params[0] = spa_format_audio_raw_build(&b, SPA_PARAM_EnumFormat, &info);

        const int res = pw_stream_connect(
            m_stream,
            PW_DIRECTION_INPUT,
            PW_ID_ANY,
            static_cast<pw_stream_flags>(
                PW_STREAM_FLAG_AUTOCONNECT |
                PW_STREAM_FLAG_MAP_BUFFERS |
                PW_STREAM_FLAG_RT_PROCESS |
                PW_STREAM_FLAG_DONT_RECONNECT
            ),
            params,
            1
        );
        if (res < 0) {
            pw_stream_destroy(m_stream);
            m_stream = nullptr;
        }
    }

    pw_thread_loop_unlock(loop);

    if (m_stream) {
        m_active = true;
        emit activeChanged();
        m_uiTimer.start();
    }
#else
    Q_UNUSED(targetObject);
    Q_UNUSED(captureSink);
#endif
}

void NativePwPeakMonitor::stopStream() {
    m_connectTimer.stop();
    m_disconnectTimer.stop();
    m_pendingTarget.clear();
    m_uiTimer.stop();
#ifdef EDGEDECK_HAS_PIPEWIRE
    if (m_stream) {
        pw_thread_loop *loop = PipewireLoopHost::instance().loop();
        if (loop) {
            pw_thread_loop_lock(loop);
            pw_stream_disconnect(m_stream);
            pw_stream_destroy(m_stream);
            m_stream = nullptr;
            pw_thread_loop_unlock(loop);
        }
    }
#endif
    m_currentTarget.clear();
    m_rtStreaming.store(false, std::memory_order_relaxed);
    m_rtPeakL.store(0.0f, std::memory_order_relaxed);
    m_rtPeakR.store(0.0f, std::memory_order_relaxed);

    if (m_active) {
        m_active = false;
        emit activeChanged();
    }
    if (m_displayL > 0.0f || m_displayR > 0.0f) {
        m_displayL = 0.0f;
        m_displayR = 0.0f;
        m_peaks = {0.0, 0.0};
        emit peaksChanged();
    }
}

void NativePwPeakMonitor::onUiTick() {
    const float rawL = m_rtPeakL.exchange(0.0f, std::memory_order_relaxed);
    const float rawR = m_rtPeakR.exchange(0.0f, std::memory_order_relaxed);

    // Perceptual dBFS mapping (-48 dB .. 0 dB -> 0.0 .. 1.0) so meters match
    // perceptual volume curves and stay readable across all 14 segments.
    auto toPerceptual = [](float lin) -> float {
        if (lin < 0.00398f) return 0.0f; // < -48 dB silence gate
        const float db = 20.0f * std::log10(std::min(1.0f, lin));
        return std::clamp((db + 48.0f) / 48.0f, 0.0f, 1.0f);
    };

    const float pL = toPerceptual(rawL);
    const float pR = toPerceptual(rawR);

    float nextL = std::max(pL, m_displayL * 0.80f);
    float nextR = std::max(pR, m_displayR * 0.80f);
    if (nextL < 0.015f) nextL = 0.0f;
    if (nextR < 0.015f) nextR = 0.0f;

    if (std::fabs(nextL - m_displayL) > 0.004f || std::fabs(nextR - m_displayR) > 0.004f) {
        m_displayL = nextL;
        m_displayR = nextR;
        m_peaks = {static_cast<double>(m_displayL), static_cast<double>(m_displayR)};
        emit peaksChanged();
    }
}

#ifdef EDGEDECK_HAS_PIPEWIRE
void NativePwPeakMonitor::onStateChanged(void *userdata, enum pw_stream_state /*oldState*/, enum pw_stream_state state, const char * /*error*/) {
    auto *self = static_cast<NativePwPeakMonitor *>(userdata);
    if (!self) return;
    self->m_rtStreaming.store(state == PW_STREAM_STATE_STREAMING, std::memory_order_relaxed);
}

void NativePwPeakMonitor::onProcess(void *userdata) {
    auto *self = static_cast<NativePwPeakMonitor *>(userdata);
    if (!self || !self->m_stream) return;

    pw_buffer *b = pw_stream_dequeue_buffer(self->m_stream);
    if (!b) return;

    spa_buffer *buf = b->buffer;
    if (buf && buf->n_datas > 0 && buf->datas[0].data && buf->datas[0].chunk) {
        const auto *samples = static_cast<const float *>(buf->datas[0].data);
        const uint32_t offset = buf->datas[0].chunk->offset / sizeof(float);
        const uint32_t nSamples = buf->datas[0].chunk->size / sizeof(float);
        float maxL = 0.0f;
        float maxR = 0.0f;
        for (uint32_t i = 0; i + 1 < nSamples; i += 2) {
            const float l = std::fabs(samples[offset + i]);
            const float r = std::fabs(samples[offset + i + 1]);
            if (l > maxL) maxL = l;
            if (r > maxR) maxR = r;
        }
        if (maxL > 1.0f) maxL = 1.0f;
        if (maxR > 1.0f) maxR = 1.0f;

        float prevL = self->m_rtPeakL.load(std::memory_order_relaxed);
        while (maxL > prevL && !self->m_rtPeakL.compare_exchange_weak(prevL, maxL, std::memory_order_relaxed)) {}
        float prevR = self->m_rtPeakR.load(std::memory_order_relaxed);
        while (maxR > prevR && !self->m_rtPeakR.compare_exchange_weak(prevR, maxR, std::memory_order_relaxed)) {}
    }

    pw_stream_queue_buffer(self->m_stream, b);
}
#endif
