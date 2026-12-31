#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

// Native USB HID bridge for Elgato Stream Deck devices via libhidapi.
// Provides zero-Python hardware enumeration, model detection and brightness control.
class NativeStreamDeckHid : public QObject {
    Q_OBJECT

public:
    explicit NativeStreamDeckHid(QObject *parent = nullptr);
    ~NativeStreamDeckHid() override;

    bool isAvailable() const;
    QVariantList enumerateDevices() const;
    bool setBrightness(const QString &serial, int percent) const;

private:
    bool m_initialized = false;
};
