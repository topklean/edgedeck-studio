#include "NativeStreamDeckHid.h"

#include <QBuffer>
#include <QColor>
#include <QCryptographicHash>
#include <QFileInfo>
#include <QFont>
#include <QImage>
#include <QJsonDocument>
#include <QPainter>
#include <QPen>
#include <QRectF>
#include <QStringList>
#include <QTransform>
#include <QVariantMap>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <map>
#include <utility>
#include <vector>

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
    int keyPx;
    bool gen2;
    bool hasTouchstrip;
};

constexpr ElgatoModelInfo kElgatoModels[] = {
    { 0x0060, "original",    "Stream Deck Original",    5, 3, 0, 72,  false, false },
    { 0x006d, "original_v2", "Stream Deck Original V2", 5, 3, 0, 72,  true,  false },
    { 0x0080, "mk2",         "Stream Deck MK.2",        5, 3, 0, 72,  true,  false },
    { 0x0063, "mini",        "Stream Deck Mini",        3, 2, 0, 80,  false, false },
    { 0x0090, "mini_v2",     "Stream Deck Mini V2",     3, 2, 0, 80,  false, false },
    { 0x006c, "xl",          "Stream Deck XL",          8, 4, 0, 96,  true,  false },
    { 0x008f, "xl_v2",       "Stream Deck XL V2",       8, 4, 0, 96,  true,  false },
    { 0x0084, "plus",        "Stream Deck +",           4, 2, 4, 120, true,  true  },
    { 0x009a, "neo",         "Stream Deck Neo",         4, 2, 0, 96,  true,  false },
    { 0x0086, "pedal",       "Stream Deck Pedal",       3, 1, 0, 72,  true,  false },
};

const ElgatoModelInfo *findModel(unsigned short pid) {
    for (const auto &m : kElgatoModels) {
        if (m.pid == pid) return &m;
    }
    return nullptr;
}

struct OpenHidDevice {
    hid_device *handle = nullptr;
    QString serial;
    QString path;
    unsigned short pid = 0;
    const ElgatoModelInfo *info = nullptr;
    std::vector<uint8_t> prevKeys;
    std::vector<uint8_t> prevDialPush;
};

static std::map<QString, OpenHidDevice> g_openDevices;

static QVariantMap makeDeviceMap(const hid_device_info *cur) {
    const ElgatoModelInfo *info = findModel(cur->product_id);
    const QString serial = cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString();
    const QString fallbackSerial = serial.isEmpty() && cur->path ? QString::fromUtf8(cur->path) : serial;
    QVariantMap item;
    item.insert(QStringLiteral("vid"), static_cast<int>(cur->vendor_id));
    item.insert(QStringLiteral("pid"), static_cast<int>(cur->product_id));
    item.insert(QStringLiteral("model"), info ? QString::fromLatin1(info->modelId) : QStringLiteral("elgato_hid"));
    item.insert(QStringLiteral("name"), info ? QString::fromLatin1(info->label)
                                             : (cur->product_string ? QString::fromWCharArray(cur->product_string) : QStringLiteral("Elgato Stream Deck")));
    item.insert(QStringLiteral("cols"), info ? info->cols : 5);
    item.insert(QStringLiteral("rows"), info ? info->rows : 3);
    item.insert(QStringLiteral("keys"), info ? (info->cols * info->rows) : 15);
    item.insert(QStringLiteral("dials"), info ? info->dials : 0);
    item.insert(QStringLiteral("keyPx"), info ? info->keyPx : 96);
    item.insert(QStringLiteral("touchstrip"), info ? info->hasTouchstrip : false);
    item.insert(QStringLiteral("supported"), true);
    item.insert(QStringLiteral("connected"), true);
    item.insert(QStringLiteral("path"), cur->path ? QString::fromUtf8(cur->path) : QString());
    item.insert(QStringLiteral("serial"), fallbackSerial);
    return item;
}

static bool sendGen2KeyJpeg(hid_device *handle, int keyIndex, const QByteArray &img) {
    constexpr int kPacketSize = 1024;
    constexpr int kHeaderSize = 8;
    constexpr int kMaxPayload = kPacketSize - kHeaderSize;
    int offset = 0;
    int pageNum = 0;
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
        if (hid_write(handle, buf, kPacketSize) < 0) return false;
        offset += chunkLen;
        pageNum += 1;
    }
    return true;
}

static bool sendPlusTouchstripJpeg(hid_device *handle, const QByteArray &img, int width, int height) {
    constexpr int kPacketSize = 1024;
    constexpr int kHeaderSize = 16;
    constexpr int kMaxPayload = kPacketSize - kHeaderSize;
    int offset = 0;
    int pageNum = 0;
    while (offset < img.size()) {
        const int chunkLen = std::min(kMaxPayload, static_cast<int>(img.size()) - offset);
        const bool isLast = (offset + chunkLen >= img.size());
        unsigned char buf[kPacketSize];
        std::memset(buf, 0, sizeof(buf));
        buf[0] = 0x02;
        buf[1] = 0x0c;
        buf[2] = 0x00; buf[3] = 0x00; // x = 0
        buf[4] = 0x00; buf[5] = 0x00; // y = 0
        buf[6] = static_cast<unsigned char>(width & 0xFF);
        buf[7] = static_cast<unsigned char>((width >> 8) & 0xFF);
        buf[8] = static_cast<unsigned char>(height & 0xFF);
        buf[9] = static_cast<unsigned char>((height >> 8) & 0xFF);
        buf[10] = isLast ? 0x01 : 0x00;
        buf[11] = static_cast<unsigned char>(pageNum & 0xFF);
        buf[12] = static_cast<unsigned char>((pageNum >> 8) & 0xFF);
        buf[13] = static_cast<unsigned char>(chunkLen & 0xFF);
        buf[14] = static_cast<unsigned char>((chunkLen >> 8) & 0xFF);
        buf[15] = 0x00;
        std::memcpy(buf + kHeaderSize, img.constData() + offset, static_cast<size_t>(chunkLen));
        if (hid_write(handle, buf, kPacketSize) < 0) return false;
        offset += chunkLen;
        pageNum += 1;
    }
    return true;
}
} // namespace
#endif

static QColor parseColor(const QString &hex, const QColor &fallback) {
    if (hex.isEmpty()) return fallback;
    QColor c(hex);
    return c.isValid() ? c : fallback;
}

static QString normalizeFilePath(const QString &raw) {
    QString p = raw.trimmed();
    if (p.startsWith(QStringLiteral("file://"))) p = p.mid(7);
    return p;
}

NativeStreamDeckHid::NativeStreamDeckHid(QObject *parent)
    : QObject(parent)
{
#ifdef EDGEDECK_HAS_HIDAPI
    m_initialized = (hid_init() == 0);
#endif
}

NativeStreamDeckHid::~NativeStreamDeckHid() {
    stopMonitoring();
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
        result.append(makeDeviceMap(cur));
    }
    if (devs) hid_free_enumeration(devs);
#endif
    return result;
}

void NativeStreamDeckHid::startMonitoring() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || m_monitoring.exchange(true)) return;
    m_monitorThread = QThread::create([this]() { monitorLoop(); });
    m_monitorThread->setObjectName(QStringLiteral("edgedeck-sd-hid"));
    m_monitorThread->start();
#endif
}

void NativeStreamDeckHid::stopMonitoring() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_monitoring.exchange(false)) return;
    if (m_monitorThread) {
        m_monitorThread->wait(1500);
        delete m_monitorThread;
        m_monitorThread = nullptr;
    }
    QMutexLocker locker(&m_devMutex);
    for (auto &kv : g_openDevices) {
        if (kv.second.handle) hid_close(kv.second.handle);
    }
    g_openDevices.clear();
#endif
}

void NativeStreamDeckHid::monitorLoop() {
#ifdef EDGEDECK_HAS_HIDAPI
    int scanTicks = 100; // Force immediate first scan
    QStringList lastSerials;

    while (m_monitoring.load()) {
        if (scanTicks >= 60) {
            scanTicks = 0;
            QVariantList currentList;
            QStringList currentSerials;
            std::map<QString, std::pair<QString, unsigned short>> found;

            hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
            for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
                QVariantMap m = makeDeviceMap(cur);
                const QString ser = m.value(QStringLiteral("serial")).toString();
                if (ser.isEmpty() || found.count(ser)) continue;
                found[ser] = { m.value(QStringLiteral("path")).toString(), cur->product_id };
                currentList.append(m);
                currentSerials.append(ser);
            }
            if (devs) hid_free_enumeration(devs);
            currentSerials.sort();

            bool topologyChanged = (currentSerials != lastSerials);
            {
                QMutexLocker locker(&m_devMutex);
                // Close removed devices
                for (auto it = g_openDevices.begin(); it != g_openDevices.end(); ) {
                    if (!found.count(it->first)) {
                        if (it->second.handle) hid_close(it->second.handle);
                        it = g_openDevices.erase(it);
                        topologyChanged = true;
                    } else {
                        ++it;
                    }
                }
                // Open newly connected devices
                for (const auto &kv : found) {
                    if (!g_openDevices.count(kv.first)) {
                        hid_device *h = hid_open_path(kv.second.first.toUtf8().constData());
                        if (h) {
                            OpenHidDevice od;
                            od.handle = h;
                            od.serial = kv.first;
                            od.path = kv.second.first;
                            od.pid = kv.second.second;
                            od.info = findModel(od.pid);
                            const int keyCount = od.info ? (od.info->cols * od.info->rows) : 15;
                            od.prevKeys.assign(static_cast<size_t>(keyCount), 0);
                            const int dialCount = od.info ? od.info->dials : 0;
                            od.prevDialPush.assign(static_cast<size_t>(dialCount), 0);
                            g_openDevices[kv.first] = std::move(od);
                            topologyChanged = true;
                        }
                    }
                }
            }
            if (topologyChanged) {
                lastSerials = currentSerials;
                {
                    QMutexLocker locker(&m_devMutex);
                    m_keyHashCache.clear();
                    m_stripHashCache.clear();
                }
                emit devicesChanged(currentList);
            }
        }

        bool anyRead = false;
        {
            QMutexLocker locker(&m_devMutex);
            for (auto &kv : g_openDevices) {
                OpenHidDevice &dev = kv.second;
                if (!dev.handle) continue;
                unsigned char buf[512];
                const int n = hid_read_timeout(dev.handle, buf, sizeof(buf), 15);
                if (n <= 0) continue;
                anyRead = true;

                const bool gen2 = (!dev.info || dev.info->gen2);
                if (gen2 && buf[0] == 0x01 && buf[1] == 0x00 && n >= 4) {
                    // Gen2 key states at offset 4
                    const size_t kCount = dev.prevKeys.size();
                    for (size_t i = 0; i < kCount && static_cast<int>(4 + i) < n; ++i) {
                        const uint8_t st = buf[4 + i] ? 1 : 0;
                        if (st != dev.prevKeys[i]) {
                            dev.prevKeys[i] = st;
                            emit keyEvent(dev.serial, static_cast<int>(i), st != 0);
                        }
                    }
                } else if (!gen2 && buf[0] == 0x01 && n >= 2) {
                    // Gen1 key states at offset 1
                    const size_t kCount = dev.prevKeys.size();
                    for (size_t i = 0; i < kCount && static_cast<int>(1 + i) < n; ++i) {
                        const uint8_t st = buf[1 + i] ? 1 : 0;
                        if (st != dev.prevKeys[i]) {
                            dev.prevKeys[i] = st;
                            emit keyEvent(dev.serial, static_cast<int>(i), st != 0);
                        }
                    }
                } else if (gen2 && buf[0] == 0x01 && buf[1] == 0x03 && n >= 9) {
                    // Stream Deck + dials
                    const uint8_t sub = buf[4];
                    const size_t dCount = dev.prevDialPush.size();
                    if (sub == 0x00) {
                        for (size_t d = 0; d < dCount && static_cast<int>(5 + d) < n; ++d) {
                            const uint8_t st = buf[5 + d] ? 1 : 0;
                            if (st != dev.prevDialPush[d]) {
                                dev.prevDialPush[d] = st;
                                emit dialPress(dev.serial, static_cast<int>(d), st != 0);
                            }
                        }
                    } else if (sub == 0x01) {
                        for (size_t d = 0; d < dCount && static_cast<int>(5 + d) < n; ++d) {
                            const int8_t delta = static_cast<int8_t>(buf[5 + d]);
                            if (delta != 0) {
                                emit dialTurn(dev.serial, static_cast<int>(d), static_cast<int>(delta));
                            }
                        }
                    }
                } else if (gen2 && buf[0] == 0x01 && buf[1] == 0x02 && n >= 14) {
                    // Stream Deck + touchscreen
                    const uint8_t t = buf[4];
                    const int x = buf[6] | (buf[7] << 8);
                    const int y = buf[8] | (buf[9] << 8);
                    const int x2 = buf[10] | (buf[11] << 8);
                    const int y2 = buf[12] | (buf[13] << 8);
                    QString evType = QStringLiteral("short");
                    if (t == 2) evType = QStringLiteral("long");
                    else if (t == 3) evType = QStringLiteral("drag");
                    emit touchEvent(dev.serial, evType, x, y, x2, y2);
                }
            }
        }
        if (!anyRead) {
            QThread::msleep(30);
        }
        scanTicks += 1;
    }
#endif
}

bool NativeStreamDeckHid::setBrightness(const QString &serial, int percent) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    const unsigned char clamped = static_cast<unsigned char>(std::clamp(percent, 0, 100));
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it != g_openDevices.end() && it->second.handle) {
        const bool gen2 = (!it->second.info || it->second.info->gen2);
        if (gen2) {
            unsigned char report[32] = {};
            report[0] = 0x03; report[1] = 0x08; report[2] = clamped;
            return hid_send_feature_report(it->second.handle, report, sizeof(report)) >= 0;
        } else {
            unsigned char report[17] = {};
            report[0] = 0x05; report[1] = 0x55; report[2] = 0xaa; report[3] = 0xd1; report[4] = 0x01; report[5] = clamped;
            return hid_send_feature_report(it->second.handle, report, sizeof(report)) >= 0;
        }
    }
    return false;
#else
    Q_UNUSED(serial);
    Q_UNUSED(percent);
    return false;
#endif
}

bool NativeStreamDeckHid::resetDevice(const QString &serial) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it != g_openDevices.end() && it->second.handle) {
        const bool gen2 = (!it->second.info || it->second.info->gen2);
        if (gen2) {
            unsigned char report[32] = {};
            report[0] = 0x03; report[1] = 0x02;
            return hid_send_feature_report(it->second.handle, report, sizeof(report)) >= 0;
        } else {
            unsigned char report[17] = {};
            report[0] = 0x0b; report[1] = 0x63;
            return hid_send_feature_report(it->second.handle, report, sizeof(report)) >= 0;
        }
    }
    return false;
#else
    Q_UNUSED(serial);
    return false;
#endif
}

bool NativeStreamDeckHid::writeKeyJpegToSerial(const QString &serial, int keyIndex, const QByteArray &jpegBytes) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || keyIndex < 0 || jpegBytes.isEmpty()) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it == g_openDevices.end() || !it->second.handle) return false;
    const bool gen2 = (!it->second.info || it->second.info->gen2);
    if (!gen2) return false;
    return sendGen2KeyJpeg(it->second.handle, keyIndex, jpegBytes);
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(jpegBytes);
    return false;
#endif
}

bool NativeStreamDeckHid::writeTouchstripJpegToSerial(const QString &serial, const QByteArray &jpegBytes, int width, int height) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || jpegBytes.isEmpty()) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it == g_openDevices.end() || !it->second.handle) return false;
    if (!it->second.info || !it->second.info->hasTouchstrip) return false;
    return sendPlusTouchstripJpeg(it->second.handle, jpegBytes, width, height);
#else
    Q_UNUSED(serial);
    Q_UNUSED(jpegBytes);
    Q_UNUSED(width);
    Q_UNUSED(height);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeyImageBase64(const QString &serial, int keyIndex, const QString &base64Bytes) {
    const QByteArray img = QByteArray::fromBase64(base64Bytes.toLatin1());
    return writeKeyJpegToSerial(serial, keyIndex, img);
}

bool NativeStreamDeckHid::setKeySvg(const QString &serial, int keyIndex, const QString &svgText, int size) {
#ifdef EDGEDECK_HAS_QTSVG
    const int dim = std::clamp(size, 48, 256);
    QSvgRenderer renderer(svgText.toUtf8());
    if (!renderer.isValid()) return false;
    QImage img(dim, dim, QImage::Format_RGB32);
    img.fill(Qt::black);
    QPainter painter(&img);
    renderer.render(&painter);
    painter.end();

    QImage rotated = img.transformed(QTransform().rotate(180));
    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!rotated.save(&buf, "JPEG", 90)) return false;
    return writeKeyJpegToSerial(serial, keyIndex, jpegBytes);
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(svgText);
    Q_UNUSED(size);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeySpec(const QString &serial, int keyIndex, const QVariantMap &spec) {
    const QString cacheKey = serial + QStringLiteral(":") + QString::number(keyIndex);
    const QByteArray digest = QCryptographicHash::hash(
        QJsonDocument::fromVariant(spec).toJson(QJsonDocument::Compact),
        QCryptographicHash::Sha1);
    {
        QMutexLocker locker(&m_devMutex);
        if (m_keyHashCache.value(cacheKey) == digest) {
            return true;
        }
    }

    int dim = 96;
#ifdef EDGEDECK_HAS_HIDAPI
    {
        QMutexLocker locker(&m_devMutex);
        auto it = g_openDevices.find(serial);
        if (it != g_openDevices.end() && it->second.info) {
            dim = it->second.info->keyPx;
        }
    }
#endif

    QImage img(dim, dim, QImage::Format_RGB32);
    const QColor bg = parseColor(spec.value(QStringLiteral("bgColor")).toString(), QColor(QStringLiteral("#141824")));
    const QColor fg = parseColor(spec.value(QStringLiteral("textColor")).toString(), QColor(QStringLiteral("#f8fafc")));
    const QColor accent = parseColor(spec.value(QStringLiteral("accentColor")).toString(), QColor(QStringLiteral("#6366f1")));
    const bool active = spec.value(QStringLiteral("active")).toBool();
    img.fill(bg);

    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);

    // Optional background image
    const QString bgPath = normalizeFilePath(spec.value(QStringLiteral("bgImagePath")).toString());
    if (!bgPath.isEmpty() && QFileInfo::exists(bgPath)) {
        QImage bgImg(bgPath);
        if (!bgImg.isNull()) {
            p.drawImage(QRect(0, 0, dim, dim), bgImg.scaled(dim, dim, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation));
        }
    }

    // Active / border accent ring
    const QColor borderCol = active ? accent : parseColor(spec.value(QStringLiteral("borderColor")).toString(), QColor(255, 255, 255, 36));
    p.setPen(QPen(borderCol, active ? 4.0 : 2.0));
    p.drawRoundedRect(QRectF(2.5, 2.5, dim - 5.0, dim - 5.0), 10.0, 10.0);

    const QString title = spec.value(QStringLiteral("title")).toString().trimmed();
    const QString subtitle = spec.value(QStringLiteral("subtitle")).toString().trimmed();
    const QString iconPath = normalizeFilePath(spec.value(QStringLiteral("iconPath")).toString());
    bool drewIcon = false;

    if (!iconPath.isEmpty() && QFileInfo::exists(iconPath)) {
        const int iconSize = title.isEmpty() ? static_cast<int>(dim * 0.56) : static_cast<int>(dim * 0.42);
        const int ix = (dim - iconSize) / 2;
        const int iy = title.isEmpty() ? (dim - iconSize) / 2 : static_cast<int>(dim * 0.14);
        if (iconPath.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
#ifdef EDGEDECK_HAS_QTSVG
            QSvgRenderer r(iconPath);
            if (r.isValid()) {
                QImage iconBuf(iconSize, iconSize, QImage::Format_ARGB32_Premultiplied);
                iconBuf.fill(Qt::transparent);
                QPainter ip(&iconBuf);
                r.render(&ip);
                ip.setCompositionMode(QPainter::CompositionMode_SourceIn);
                ip.fillRect(iconBuf.rect(), fg);
                ip.end();
                p.drawImage(ix, iy, iconBuf);
                drewIcon = true;
            }
#endif
        } else {
            QImage ic(iconPath);
            if (!ic.isNull()) {
                p.drawImage(QRect(ix, iy, iconSize, iconSize), ic.scaled(iconSize, iconSize, Qt::KeepAspectRatio, Qt::SmoothTransformation));
                drewIcon = true;
            }
        }
    }

    if (!title.isEmpty()) {
        QFont f(QStringLiteral("Sans Serif"));
        f.setBold(true);
        f.setPixelSize(std::max(10, dim / (drewIcon ? 7 : 6)));
        p.setFont(f);
        p.setPen(fg);
        const QRect textRect = drewIcon
            ? QRect(5, static_cast<int>(dim * 0.58), dim - 10, static_cast<int>(dim * 0.36))
            : QRect(5, static_cast<int>(dim * 0.16), dim - 10, static_cast<int>(dim * (subtitle.isEmpty() ? 0.68 : 0.44)));
        p.drawText(textRect, Qt::AlignCenter | Qt::TextWordWrap, title);
    }
    if (!subtitle.isEmpty()) {
        QFont sf(QStringLiteral("Sans Serif"));
        sf.setPixelSize(std::max(9, dim / 8));
        p.setFont(sf);
        p.setPen(active ? accent : QColor(203, 213, 225));
        p.drawText(QRect(5, static_cast<int>(dim * 0.66), dim - 10, static_cast<int>(dim * 0.28)),
                   Qt::AlignCenter | Qt::TextSingleLine, subtitle);
    }
    p.end();

    QImage rotated = img.transformed(QTransform().rotate(180));
    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!rotated.save(&buf, "JPEG", 90)) return false;

    const bool ok = writeKeyJpegToSerial(serial, keyIndex, jpegBytes);
    if (ok) {
        QMutexLocker locker(&m_devMutex);
        m_keyHashCache.insert(cacheKey, digest);
    }
    return ok;
}

bool NativeStreamDeckHid::setTouchstripSpecs(const QString &serial, const QVariantList &stripSlots) {
    const QByteArray digest = QCryptographicHash::hash(
        QJsonDocument::fromVariant(stripSlots).toJson(QJsonDocument::Compact),
        QCryptographicHash::Sha1);
    {
        QMutexLocker locker(&m_devMutex);
        if (m_stripHashCache.value(serial) == digest) {
            return true;
        }
    }

    constexpr int kW = 800;
    constexpr int kH = 100;
    QImage img(kW, kH, QImage::Format_RGB32);
    img.fill(QColor(QStringLiteral("#0f131d")));

    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);
    const int count = std::max(1, std::min(4, static_cast<int>(stripSlots.size())));
    const int slotW = kW / count;

    for (int i = 0; i < count; ++i) {
        const QVariantMap s = stripSlots.at(i).toMap();
        const int x0 = i * slotW;
        const QColor accent = parseColor(s.value(QStringLiteral("accentColor")).toString(), QColor(QStringLiteral("#6366f1")));
        const QColor fg = parseColor(s.value(QStringLiteral("textColor")).toString(), QColor(QStringLiteral("#f8fafc")));
        const QString title = s.value(QStringLiteral("title")).toString().trimmed();
        const QString value = s.value(QStringLiteral("valueText")).toString().trimmed();
        const double frac = std::clamp(s.value(QStringLiteral("fraction"), -1.0).toDouble(), -1.0, 1.0);

        if (i > 0) {
            p.setPen(QPen(QColor(255, 255, 255, 28), 1.0));
            p.drawLine(x0, 10, x0, kH - 10);
        }

        QFont tf(QStringLiteral("Sans Serif"));
        tf.setBold(true);
        tf.setPixelSize(16);
        p.setFont(tf);
        p.setPen(fg);
        p.drawText(QRect(x0 + 10, 12, slotW - 20, 26), Qt::AlignCenter | Qt::TextSingleLine, title);

        if (!value.isEmpty()) {
            QFont vf(QStringLiteral("Sans Serif"));
            vf.setPixelSize(14);
            p.setFont(vf);
            p.setPen(accent);
            p.drawText(QRect(x0 + 10, 42, slotW - 20, 22), Qt::AlignCenter | Qt::TextSingleLine, value);
        }

        if (frac >= 0.0) {
            const int barX = x0 + 18;
            const int barW = slotW - 36;
            const int barY = 74;
            p.setPen(Qt::NoPen);
            p.setBrush(QColor(255, 255, 255, 36));
            p.drawRoundedRect(QRect(barX, barY, barW, 10), 5, 5);
            p.setBrush(accent);
            p.drawRoundedRect(QRect(barX, barY, static_cast<int>(barW * frac), 10), 5, 5);
        }
    }
    p.end();

    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!img.save(&buf, "JPEG", 90)) return false;

    const bool ok = writeTouchstripJpegToSerial(serial, jpegBytes, kW, kH);
    if (ok) {
        QMutexLocker locker(&m_devMutex);
        m_stripHashCache.insert(serial, digest);
    }
    return ok;
}

bool NativeStreamDeckHid::clearKey(const QString &serial, int keyIndex) {
    static const QString kBlankJpegB64 = QStringLiteral(
        "/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////"
        "wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=");
    {
        QMutexLocker locker(&m_devMutex);
        m_keyHashCache.remove(serial + QStringLiteral(":") + QString::number(keyIndex));
    }
    return setKeyImageBase64(serial, keyIndex, kBlankJpegB64);
}
