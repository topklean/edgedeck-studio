#include "NativeStreamDeckHid.h"

#include <QBuffer>
#include <QImage>
#include <QPainter>
#include <QVariantMap>
#include <algorithm>
#include <cstring>

#ifdef EDGEDECK_HAS_QTSVG
#include <QSvgRenderer>
#endif

#ifdef EDGEDECK_HAS_HIDAPI
#include <hidapi/hidapi.h>

namespace {
constexpr unsigned short kElgatoVid = 0x0fd9;

struct ElgatoModelInfo {
    unsigned short pid;
    const char *modelId;
    const char *label;
    int cols;
    int rows;
    int dials;
    bool gen2;
};

constexpr ElgatoModelInfo kElgatoModels[] = {
    { 0x0060, "original",    "Stream Deck Original",    5, 3, 0, false },
    { 0x006d, "original_v2", "Stream Deck Original V2", 5, 3, 0, true  },
    { 0x0080, "mk2",         "Stream Deck MK.2",        5, 3, 0, true  },
    { 0x0063, "mini",        "Stream Deck Mini",        3, 2, 0, false },
    { 0x0090, "mini_v2",     "Stream Deck Mini V2",     3, 2, 0, false },
    { 0x006c, "xl",          "Stream Deck XL",          8, 4, 0, true  },
    { 0x008f, "xl_v2",       "Stream Deck XL V2",       8, 4, 0, true  },
    { 0x0084, "plus",        "Stream Deck +",           4, 2, 4, true  },
    { 0x009a, "neo",         "Stream Deck Neo",         4, 2, 0, true  },
    { 0x0086, "pedal",       "Stream Deck Pedal",       3, 1, 0, true  },
};

const ElgatoModelInfo *findModel(unsigned short pid) {
    for (const auto &m : kElgatoModels) {
        if (m.pid == pid) return &m;
    }
    return nullptr;
}
} // namespace
#endif

NativeStreamDeckHid::NativeStreamDeckHid(QObject *parent)
    : QObject(parent)
{
#ifdef EDGEDECK_HAS_HIDAPI
    m_initialized = (hid_init() == 0);
#endif
}

NativeStreamDeckHid::~NativeStreamDeckHid() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (m_initialized) {
        hid_exit();
        m_initialized = false;
    }
#endif
}

bool NativeStreamDeckHid::isAvailable() const {
#ifdef EDGEDECK_HAS_HIDAPI
    return m_initialized;
#else
    return false;
#endif
}

QVariantList NativeStreamDeckHid::enumerateDevices() const {
    QVariantList result;
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return result;
    hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
    for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
        const ElgatoModelInfo *info = findModel(cur->product_id);
        QVariantMap item;
        item.insert(QStringLiteral("vid"), static_cast<int>(cur->vendor_id));
        item.insert(QStringLiteral("pid"), static_cast<int>(cur->product_id));
        item.insert(QStringLiteral("model"), info ? QString::fromLatin1(info->modelId) : QStringLiteral("elgato_hid"));
        item.insert(QStringLiteral("name"), info ? QString::fromLatin1(info->label) : (cur->product_string ? QString::fromWCharArray(cur->product_string) : QStringLiteral("Elgato Stream Deck")));
        item.insert(QStringLiteral("cols"), info ? info->cols : 5);
        item.insert(QStringLiteral("rows"), info ? info->rows : 3);
        item.insert(QStringLiteral("keys"), info ? (info->cols * info->rows) : 15);
        item.insert(QStringLiteral("dials"), info ? info->dials : 0);
        item.insert(QStringLiteral("path"), cur->path ? QString::fromUtf8(cur->path) : QString());
        item.insert(QStringLiteral("serial"), cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString());
        result.append(item);
    }
    if (devs) hid_free_enumeration(devs);
#endif
    return result;
}

bool NativeStreamDeckHid::setBrightness(const QString &serial, int percent) const {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    const unsigned char clamped = static_cast<unsigned char>(std::clamp(percent, 0, 100));
    hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
    bool ok = false;
    for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
        const ElgatoModelInfo *info = findModel(cur->product_id);
        if (!info) continue;
        const QString curSerial = cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString();
        if (!serial.isEmpty() && curSerial != serial) continue;
        hid_device *handle = hid_open_path(cur->path);
        if (!handle) continue;
        if (info->gen2) {
            unsigned char report[32];
            std::memset(report, 0, sizeof(report));
            report[0] = 0x03;
            report[1] = 0x08;
            report[2] = clamped;
            ok = (hid_send_feature_report(handle, report, sizeof(report)) >= 0);
        } else {
            unsigned char report[17];
            std::memset(report, 0, sizeof(report));
            report[0] = 0x05;
            report[1] = 0x55;
            report[2] = 0xaa;
            report[3] = 0xd1;
            report[4] = 0x01;
            report[5] = clamped;
            ok = (hid_send_feature_report(handle, report, sizeof(report)) >= 0);
        }
        hid_close(handle);
        if (ok) break;
    }
    if (devs) hid_free_enumeration(devs);
    return ok;
#else
    Q_UNUSED(serial);
    Q_UNUSED(percent);
    return false;
#endif
}

bool NativeStreamDeckHid::resetDevice(const QString &serial) const {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
    bool ok = false;
    for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
        const ElgatoModelInfo *info = findModel(cur->product_id);
        const QString curSerial = cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString();
        if (!serial.isEmpty() && curSerial != serial) continue;
        hid_device *handle = hid_open_path(cur->path);
        if (!handle) continue;
        if (!info || info->gen2) {
            unsigned char report[32];
            std::memset(report, 0, sizeof(report));
            report[0] = 0x03;
            report[1] = 0x02;
            ok = (hid_send_feature_report(handle, report, sizeof(report)) >= 0);
        } else {
            unsigned char report[17];
            std::memset(report, 0, sizeof(report));
            report[0] = 0x0b;
            report[1] = 0x63;
            ok = (hid_send_feature_report(handle, report, sizeof(report)) >= 0);
        }
        hid_close(handle);
        if (ok) break;
    }
    if (devs) hid_free_enumeration(devs);
    return ok;
#else
    Q_UNUSED(serial);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeyImageBase64(const QString &serial, int keyIndex, const QString &base64Bytes) const {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || keyIndex < 0) return false;
    const QByteArray img = QByteArray::fromBase64(base64Bytes.toLatin1());
    if (img.isEmpty()) return false;

    hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
    bool ok = false;
    for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
        const ElgatoModelInfo *info = findModel(cur->product_id);
        const QString curSerial = cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString();
        if (!serial.isEmpty() && curSerial != serial) continue;
        hid_device *handle = hid_open_path(cur->path);
        if (!handle) continue;

        // Gen2 chunked JPEG upload (1024-byte HID output reports: 8-byte header + up to 1016-byte payload)
        if (!info || info->gen2) {
            constexpr int kPacketSize = 1024;
            constexpr int kHeaderSize = 8;
            constexpr int kMaxPayload = kPacketSize - kHeaderSize;
            int offset = 0;
            int pageNum = 0;
            ok = true;
            while (offset < img.size()) {
                const int chunkLen = std::min(kMaxPayload, static_cast<int>(img.size()) - offset);
                const bool isLast = (offset + chunkLen >= img.size());
                unsigned char buf[kPacketSize];
                std::memset(buf, 0, sizeof(buf));
                buf[0] = 0x02;
                buf[1] = 0x07;
                buf[2] = static_cast<unsigned char>(keyIndex & 0xFF);
                buf[3] = isLast ? 0x01 : 0x00;
                buf[4] = static_cast<unsigned char>(chunkLen & 0xFF);
                buf[5] = static_cast<unsigned char>((chunkLen >> 8) & 0xFF);
                buf[6] = static_cast<unsigned char>(pageNum & 0xFF);
                buf[7] = static_cast<unsigned char>((pageNum >> 8) & 0xFF);
                std::memcpy(buf + kHeaderSize, img.constData() + offset, static_cast<size_t>(chunkLen));
                if (hid_write(handle, buf, kPacketSize) < 0) {
                    ok = false;
                    break;
                }
                offset += chunkLen;
                pageNum += 1;
            }
        }
        hid_close(handle);
        if (ok) break;
    }
    if (devs) hid_free_enumeration(devs);
    return ok;
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(base64Bytes);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeySvg(const QString &serial, int keyIndex, const QString &svgText, int size) const {
#ifdef EDGEDECK_HAS_QTSVG
    const int dim = std::clamp(size, 48, 256);
    QSvgRenderer renderer(svgText.toUtf8());
    if (!renderer.isValid()) return false;
    QImage img(dim, dim, QImage::Format_RGB32);
    img.fill(Qt::black);
    QPainter painter(&img);
    renderer.render(&painter);
    painter.end();

    // Gen2 Stream Decks expect 180-deg rotated JPEG bytes
    QImage rotated = img.transformed(QTransform().rotate(180));
    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!rotated.save(&buf, "JPEG", 90)) return false;
    return setKeyImageBase64(serial, keyIndex, QString::fromLatin1(jpegBytes.toBase64()));
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(svgText);
    Q_UNUSED(size);
    return false;
#endif
}

bool NativeStreamDeckHid::clearKey(const QString &serial, int keyIndex) const {
    // Minimal 1x1 black JPEG base64 (universal blank key on Gen2 Stream Decks)
    static const QString kBlankJpegB64 = QStringLiteral(
        "/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////"
        "wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=");
    return setKeyImageBase64(serial, keyIndex, kBlankJpegB64);
}
