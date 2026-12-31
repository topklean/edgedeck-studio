#include "NativeStreamDeckHid.h"

#include <QVariantMap>
#include <algorithm>
#include <cstring>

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
