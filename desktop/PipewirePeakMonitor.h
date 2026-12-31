#pragma once

#include <QObject>
#include <QTimer>
#include <QVariant>
#include <QVariantList>
#include <atomic>

#ifdef EDGEDECK_HAS_PIPEWIRE
#include <pipewire/pipewire.h>
#endif

// Native PipeWire stereo peak monitor (60/30 fps, zero subprocess, RT-safe).
// Implements the Quickshell.Services.Pipewire.PwNodePeakMonitor interface.
class NativePwPeakMonitor : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariant node READ node WRITE setNode NOTIFY nodeChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    Q_PROPERTY(QVariantList channels READ channels NOTIFY channelsChanged)
    Q_PROPERTY(QVariantList peaks READ peaks NOTIFY peaksChanged)

public:
    explicit NativePwPeakMonitor(QObject *parent = nullptr);
    ~NativePwPeakMonitor() override;

    QVariant node() const { return m_node; }
    void setNode(const QVariant &node);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool enabled);

    bool active() const { return m_active; }
    QVariantList channels() const { return m_channels; }
    QVariantList peaks() const { return m_peaks; }

#ifdef EDGEDECK_HAS_PIPEWIRE
    static void onProcess(void *userdata);
    static void onStateChanged(void *userdata, enum pw_stream_state oldState, enum pw_stream_state state, const char *error);
#endif

signals:
    void nodeChanged();
    void enabledChanged();
    void activeChanged();
    void channelsChanged();
    void peaksChanged();

private slots:
    void onUiTick();

private:
    void updateStream();
    void startStream(const QString &targetObject, bool captureSink);
    void stopStream();

#ifdef EDGEDECK_HAS_PIPEWIRE
    pw_stream *m_stream = nullptr;
#endif

    QVariant m_node;
    bool m_enabled = false;
    bool m_active = false;
    QString m_pendingTarget;
    bool m_pendingCaptureSink = false;
    QString m_currentTarget;
    bool m_currentCaptureSink = false;
    QVariantList m_channels;
    QVariantList m_peaks;
    float m_displayL = 0.0f;
    float m_displayR = 0.0f;
    std::atomic<float> m_rtPeakL{0.0f};
    std::atomic<float> m_rtPeakR{0.0f};
    std::atomic<bool> m_rtStreaming{false};
    QTimer m_uiTimer;
    QTimer m_connectTimer;
    QTimer m_disconnectTimer;
};
