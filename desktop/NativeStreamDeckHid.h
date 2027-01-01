#pragma once

#include <QByteArray>
#include <QHash>
#include <QMutex>
#include <QObject>
#include <QString>
#include <QThread>
#include <QVariantList>
#include <QVariantMap>
#include <atomic>
#include <map>

// Native USB HID bridge for Elgato Stream Deck devices via libhidapi.
// Provides zero-Python hardware enumeration, sysfs-gated hotplug monitoring, non-blocking
// key/dial/touch input events, and 100% asynchronous background writes (brightness, blank,
// reset, chunked Gen2 JPEG key & Stream Deck + touchstrip rendering) so the Qt UI thread
// never stalls on USB I/O.
class NativeStreamDeckHid : public QObject {
    Q_OBJECT

public:
    explicit NativeStreamDeckHid(const QString &rootDir = QString(), QObject *parent = nullptr);
    ~NativeStreamDeckHid() override;

    bool isAvailable() const;
    QVariantList enumerateDevices() const;

    void startMonitoring();
    void stopMonitoring();
    void rescan();

    bool setBrightness(const QString &serial, int percent);
    bool resetDevice(const QString &serial);
    bool blankDevice(const QString &serial);
    bool setKeyImageBase64(const QString &serial, int keyIndex, const QString &base64Bytes);
    bool setKeySvg(const QString &serial, int keyIndex, const QString &svgText, int size = 96);
    bool setKeySpec(const QString &serial, int keyIndex, const QVariantMap &spec);
    bool setTouchstripSpecs(const QString &serial, const QVariantList &stripSlots);
    bool clearKey(const QString &serial, int keyIndex);

signals:
    void devicesChanged(const QVariantList &devices);
    void keyEvent(const QString &serial, int keyIndex, bool pressed);
    void dialTurn(const QString &serial, int dialIndex, int delta);
    void dialPress(const QString &serial, int dialIndex, bool pressed);
    void touchEvent(const QString &serial, const QString &eventType, int x, int y, int x2, int y2);

private:
    struct PendingDeviceWork {
        bool hasReset = false;
        bool hasBlank = false;
        int blankKeyCount = 0;
        QByteArray blankKeyJpeg;
        QByteArray blankStripJpeg;
        bool hasBrightness = false;
        int brightness = 75;
        std::map<int, QByteArray> rawKeyJpegs;
        bool hasTouchstrip = false;
        QByteArray touchstripJpeg;
        int touchWidth = 800;
        int touchHeight = 100;
    };

    struct CachedDeviceMeta {
        int keyPx = 96;
        int keyCount = 15;
        bool rotate180 = true;
        bool gen2 = true;
        bool hasTouchstrip = false;
    };

    void monitorLoop();
    void drainPendingWork();
    bool applyBrightnessSync(const QString &serial, int percent);
    bool applyResetSync(const QString &serial);
    bool applyBlankSync(const QString &serial, const PendingDeviceWork &work);
    bool writeKeyJpegToSerial(const QString &serial, int keyIndex, const QByteArray &jpegBytes);
    bool writeTouchstripJpegToSerial(const QString &serial, const QByteArray &jpegBytes, int width, int height);
    void invalidateCacheForSerial(const QString &serial);
    QString resolveAssetPath(const QString &raw) const;

    QString m_rootDir;
    bool m_initialized = false;
    std::atomic<bool> m_monitoring{false};
    std::atomic<bool> m_forceRescan{false};
    QThread *m_monitorThread = nullptr;
    mutable QMutex m_devMutex;
    mutable QMutex m_cmdMutex;
    std::map<QString, PendingDeviceWork> m_pendingWork;
    QHash<QString, CachedDeviceMeta> m_deviceMetaCache;
    QHash<QString, QByteArray> m_keyHashCache;
    QHash<QString, QByteArray> m_stripHashCache;
};
