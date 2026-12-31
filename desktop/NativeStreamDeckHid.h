#pragma once

#include <QByteArray>
#include <QObject>
#include <QString>
#include <QVariantList>

// Native USB HID bridge for Elgato Stream Deck devices via libhidapi.
// Provides zero-Python hardware enumeration, brightness, reset & chunked key image upload.
class NativeStreamDeckHid : public QObject {
    Q_OBJECT

public:
    explicit NativeStreamDeckHid(QObject *parent = nullptr);
    ~NativeStreamDeckHid() override;

    bool isAvailable() const;
    QVariantList enumerateDevices() const;
    bool setBrightness(const QString &serial, int percent) const;
    bool resetDevice(const QString &serial) const;
    bool setKeyImageBase64(const QString &serial, int keyIndex, const QString &base64Bytes) const;
    bool setKeySvg(const QString &serial, int keyIndex, const QString &svgText, int size = 96) const;
    bool clearKey(const QString &serial, int keyIndex) const;

private:
    bool m_initialized = false;
};
