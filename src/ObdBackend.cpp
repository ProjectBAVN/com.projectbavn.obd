#include "ObdBackend.h"

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <sys/select.h>
#include <termios.h>
#include <unistd.h>

#include <QFileInfo>
#include <QHostAddress>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QTcpSocket>

namespace {

const QString kShellSocketPath = QStringLiteral("/tmp/projectbavn-shell.sock");
constexpr quint16 kShellTcpPort = 47100;

typedef uint32_t dbus_bool_t;
typedef struct DBusConnection DBusConnection;
typedef struct DBusMessage DBusMessage;

typedef enum {
    DBUS_BUS_SESSION = 0,
    DBUS_BUS_SYSTEM = 1
} DBusBusType;

struct DBusError {
    const char *name;
    const char *message;
    unsigned int dummy1 : 1;
    unsigned int dummy2 : 1;
    unsigned int dummy3 : 1;
    unsigned int dummy4 : 1;
    unsigned int dummy5 : 1;
    void *padding1;
};

static constexpr int DBUS_TYPE_INT16 = 'n';
static constexpr int DBUS_TYPE_INT32 = 'i';
static constexpr int DBUS_TYPE_INVALID = '\0';

static const char *kVehicleService = "com.lge.car.vehicle";
static const char *kPathInfo = "/info";
static const char *kIfaceInfo = "com.lge.car.vehicle.info";
static const char *kPathSystem = "/system";
static const char *kIfaceSystem = "com.lge.car.vehicle.system";
static const char *kPathEco2 = "/drivingeco2";
static const char *kIfaceEco2 = "com.lge.car.vehicle.drivingeco2";
static const char *kPathHvac = "/hvac";
static const char *kIfaceHvac = "com.lge.car.vehicle.hvac";
static const char *kPathAdas = "/adas";
static const char *kIfaceAdas = "com.lge.car.vehicle.adas";

} // namespace

struct ObdBackend::DbusApi {
    void (*error_init)(DBusError *);
    void (*error_free)(DBusError *);
    dbus_bool_t (*error_is_set)(const DBusError *);
    DBusConnection *(*bus_get)(DBusBusType, DBusError *);
    DBusMessage *(*message_new_method_call)(const char *, const char *, const char *, const char *);
    dbus_bool_t (*message_append_args)(DBusMessage *, int, ...);
    DBusMessage *(*connection_send_with_reply_and_block)(DBusConnection *, DBusMessage *, int, DBusError *);
    dbus_bool_t (*message_get_args)(DBusMessage *, DBusError *, int, ...);
    void (*message_unref)(DBusMessage *);
};

ObdBackend::ObdBackend(QObject *parent)
    : QObject(parent)
    , m_obdStatusText(QStringLiteral("Sin adaptador conectado"))
{
    m_topInset = QFileInfo::exists(QStringLiteral("/tmp/projectbavn-statusbar.pid")) ? 48 : 0;

    connect(&m_vehicleTimer, &QTimer::timeout, this, &ObdBackend::onVehiclePollTick);
    m_vehicleTimer.start(1000);
    QTimer::singleShot(50, this, &ObdBackend::onVehiclePollTick);

    connect(&m_obdTimer, &QTimer::timeout, this, &ObdBackend::onObdPollTick);
}

ObdBackend::~ObdBackend()
{
    m_vehicleTimer.stop();
    m_obdTimer.stop();
    closeSerial();
    delete m_api;
    m_api = nullptr;
    if (m_lib) {
        dlclose(m_lib);
        m_lib = nullptr;
    }
}

void ObdBackend::notifySurfaceShown()
{
    const int desired = QFileInfo::exists(QStringLiteral("/tmp/projectbavn-statusbar.pid")) ? 48 : 0;
    if (desired != m_topInset) {
        m_topInset = desired;
        emit topInsetChanged();
    }
    ++m_repaintTick;
    emit repaintTickChanged();
    QTimer::singleShot(80, this, [this]() {
        ++m_repaintTick;
        emit repaintTickChanged();
    });
    refreshVehicle();
}

void ObdBackend::refreshVehicle()
{
    onVehiclePollTick();
}

QString ObdBackend::powerStateText() const
{
    switch (m_powerState) {
    case 0: return QStringLiteral("Apagado");
    case 1: return QStringLiteral("Encendido temporal");
    case 2: return QStringLiteral("Accesorios activo");
    case 3: return QStringLiteral("En espera");
    case 4: return QStringLiteral("Apagando");
    case 5: return QStringLiteral("Suspensión");
    default: return QStringLiteral("Sin lectura");
    }
}

QString ObdBackend::ecoStateText() const
{
    switch (m_ecoState) {
    case 1: return QStringLiteral("En espera de contacto");
    case 2: return QStringLiteral("Reiniciando viaje");
    case 3: return QStringLiteral("Recopilando (< 400 m)");
    case 4: return QStringLiteral("Activo");
    default: return QStringLiteral("No disponible");
    }
}

QString ObdBackend::consumptionUnitText() const
{
    switch (m_unitConsumption) {
    case 1: return QStringLiteral("km/L");
    case 2: return QStringLiteral("MPG US");
    case 3: return QStringLiteral("MPG UK");
    case 4: return QStringLiteral("kWh/100km");
    case 5: return QStringLiteral("mi/kWh");
    default: return QStringLiteral("L/100km");
    }
}

QString ObdBackend::distanceUnitText() const
{
    return (m_unitDistance == 1) ? QStringLiteral("mi") : QStringLiteral("km");
}

void ObdBackend::onVehiclePollTick()
{
    if (m_ipcBusy)
        return;
    requestShellVehicle();
}

void ObdBackend::requestShellVehicle()
{
    m_ipcBusy = true;
    QLocalSocket *sock = new QLocalSocket(this);
    QTimer *timeout = new QTimer(sock);
    timeout->setSingleShot(true);

    auto finishFallback = [this, sock, timeout]() {
        if (timeout->isActive())
            timeout->stop();
        sock->deleteLater();

        // Try TCP fallback before direct D-Bus
        QTcpSocket *tcp = new QTcpSocket(this);
        QTimer *tcpTimeout = new QTimer(tcp);
        tcpTimeout->setSingleShot(true);
        connect(tcpTimeout, &QTimer::timeout, this, [this, tcp]() {
            tcp->abort();
            tcp->deleteLater();
            m_ipcBusy = false;
            pollDirectDbus();
        });
        connect(tcp, &QTcpSocket::connected, this, [tcp]() {
            tcp->write("{\"cmd\":\"vehicle\"}\n");
            tcp->flush();
        });
        connect(tcp, &QTcpSocket::readyRead, this, [this, tcp, tcpTimeout]() {
            if (!tcp->canReadLine())
                return;
            tcpTimeout->stop();
            const QByteArray line = tcp->readLine().trimmed();
            tcp->disconnectFromHost();
            tcp->deleteLater();
            m_ipcBusy = false;
            const QJsonObject root = QJsonDocument::fromJson(line).object();
            if (root.value(QStringLiteral("ok")).toBool()) {
                const QJsonObject data = root.value(QStringLiteral("data")).toObject();
                if (data.value(QStringLiteral("connected")).toBool()) {
                    applyVehicleSnapshot(data);
                    return;
                }
            }
            pollDirectDbus();
        });
        connect(tcp, static_cast<void (QTcpSocket::*)(QAbstractSocket::SocketError)>(&QTcpSocket::error),
                this, [this, tcp, tcpTimeout](QAbstractSocket::SocketError) {
            tcpTimeout->stop();
            tcp->deleteLater();
            m_ipcBusy = false;
            pollDirectDbus();
        });
        tcpTimeout->start(400);
        tcp->connectToHost(QHostAddress::LocalHost, kShellTcpPort);
    };

    connect(timeout, &QTimer::timeout, this, [sock, finishFallback]() {
        sock->abort();
        finishFallback();
    });
    connect(sock, &QLocalSocket::connected, this, [sock]() {
        sock->write("{\"cmd\":\"vehicle\"}\n");
        sock->flush();
    });
    connect(sock, &QLocalSocket::readyRead, this, [this, sock, timeout]() {
        if (!sock->canReadLine())
            return;
        timeout->stop();
        const QByteArray line = sock->readLine().trimmed();
        sock->disconnectFromServer();
        sock->deleteLater();
        m_ipcBusy = false;
        const QJsonObject root = QJsonDocument::fromJson(line).object();
        if (root.value(QStringLiteral("ok")).toBool()) {
            const QJsonObject data = root.value(QStringLiteral("data")).toObject();
            if (data.value(QStringLiteral("connected")).toBool()) {
                applyVehicleSnapshot(data);
                return;
            }
        }
        pollDirectDbus();
    });
    connect(sock, static_cast<void (QLocalSocket::*)(QLocalSocket::LocalSocketError)>(&QLocalSocket::error),
            this, [finishFallback](QLocalSocket::LocalSocketError) {
        finishFallback();
    });

    timeout->start(400);
    sock->connectToServer(kShellSocketPath);
}

void ObdBackend::applyVehicleSnapshot(const QJsonObject &d)
{
    m_vehicleConnected = d.value(QStringLiteral("connected")).toBool(false);
    m_micomReady = d.value(QStringLiteral("micomReady")).toBool(false);
    m_speedKmh = d.value(QStringLiteral("speedKmh")).toDouble(-1.0);
    m_drivingRestricted = d.value(QStringLiteral("drivingRestricted")).toBool(false);
    m_powerState = d.value(QStringLiteral("powerState")).toInt(-1);
    m_ignition = d.value(QStringLiteral("ignition")).toBool(false);
    m_reargear = d.value(QStringLiteral("reargear")).toBool(false);
    m_illumination = d.value(QStringLiteral("illumination")).toBool(false);
    m_auxConnected = d.value(QStringLiteral("auxConnected")).toBool(false);
    m_nightMode = d.value(QStringLiteral("nightMode")).toBool(false);
    m_tempWarning = d.value(QStringLiteral("tempWarning")).toInt(0);
    m_voltageWarning = d.value(QStringLiteral("voltageWarning")).toInt(0);

    m_ecoState = d.value(QStringLiteral("ecoState")).toInt(0);
    m_unitConsumption = d.value(QStringLiteral("unitConsumption")).toInt(0);
    m_unitDistance = d.value(QStringLiteral("unitDistance")).toInt(0);
    m_globalScore = d.value(QStringLiteral("globalScore")).toInt(-1);
    m_gsiScore = d.value(QStringLiteral("gsiScore")).toInt(-1);
    m_accelScore = d.value(QStringLiteral("accelScore")).toInt(-1);
    m_anticipationScore = d.value(QStringLiteral("anticipationScore")).toInt(-1);
    m_avgConsumption = d.value(QStringLiteral("avgConsumption")).toDouble(-1.0);
    m_tripDistance = d.value(QStringLiteral("tripDistance")).toDouble(-1.0);
    m_tripConsumption = d.value(QStringLiteral("tripConsumption")).toDouble(-1.0);
    m_avgSpeed = d.value(QStringLiteral("avgSpeed")).toDouble(-1.0);
    m_tripTimeSec = d.value(QStringLiteral("tripTimeSec")).toInt(-1);
    m_ecoDistanceKm = d.value(QStringLiteral("ecoDistanceKm")).toDouble(-1.0);

    m_extTempValid = d.value(QStringLiteral("extTempValid")).toBool(false);
    m_extTempC = d.value(QStringLiteral("extTempC")).toInt(0);
    m_hvacMode = d.value(QStringLiteral("hvacMode")).toInt(0);
    m_hvacEco = d.value(QStringLiteral("hvacEco")).toInt(0);
    m_hvacBlower = d.value(QStringLiteral("hvacBlower")).toInt(0);
    m_hvacRearDefrost = d.value(QStringLiteral("hvacRearDefrost")).toInt(0);
    m_rvcActive = d.value(QStringLiteral("rvcActive")).toBool(false);
    m_rvcEnabled = d.value(QStringLiteral("rvcEnabled")).toBool(false);
    m_tailgate = d.value(QStringLiteral("tailgate")).toInt(0);
    m_upaActive = d.value(QStringLiteral("upaActive")).toBool(false);

    emit vehicleChanged();
}

bool ObdBackend::ensureDbus()
{
    if (m_conn && m_api)
        return true;

    if (!m_lib) {
        m_lib = dlopen("libdbus-1.so.3", RTLD_LAZY);
        if (!m_lib)
            m_lib = dlopen("libdbus-1.so", RTLD_LAZY);
        if (!m_lib)
            return false;
    }

    if (!m_api) {
        m_api = new DbusApi;
        m_api->error_init = reinterpret_cast<void (*)(DBusError *)>(dlsym(m_lib, "dbus_error_init"));
        m_api->error_free = reinterpret_cast<void (*)(DBusError *)>(dlsym(m_lib, "dbus_error_free"));
        m_api->error_is_set = reinterpret_cast<dbus_bool_t (*)(const DBusError *)>(dlsym(m_lib, "dbus_error_is_set"));
        m_api->bus_get = reinterpret_cast<DBusConnection *(*)(DBusBusType, DBusError *)>(dlsym(m_lib, "dbus_bus_get"));
        m_api->message_new_method_call = reinterpret_cast<DBusMessage *(*)(const char *, const char *, const char *, const char *)>(
            dlsym(m_lib, "dbus_message_new_method_call"));
        m_api->message_append_args = reinterpret_cast<dbus_bool_t (*)(DBusMessage *, int, ...)>(
            dlsym(m_lib, "dbus_message_append_args"));
        m_api->connection_send_with_reply_and_block = reinterpret_cast<DBusMessage *(*)(DBusConnection *, DBusMessage *, int, DBusError *)>(
            dlsym(m_lib, "dbus_connection_send_with_reply_and_block"));
        m_api->message_get_args = reinterpret_cast<dbus_bool_t (*)(DBusMessage *, DBusError *, int, ...)>(
            dlsym(m_lib, "dbus_message_get_args"));
        m_api->message_unref = reinterpret_cast<void (*)(DBusMessage *)>(dlsym(m_lib, "dbus_message_unref"));

        if (!m_api->error_init || !m_api->error_free || !m_api->error_is_set ||
            !m_api->bus_get || !m_api->message_new_method_call ||
            !m_api->message_append_args || !m_api->connection_send_with_reply_and_block ||
            !m_api->message_get_args || !m_api->message_unref) {
            delete m_api;
            m_api = nullptr;
            return false;
        }
    }

    if (!m_conn) {
        DBusError err;
        m_api->error_init(&err);
        m_conn = m_api->bus_get(DBUS_BUS_SYSTEM, &err);
        if (m_api->error_is_set(&err)) {
            m_api->error_free(&err);
            m_conn = nullptr;
            return false;
        }
        m_api->error_free(&err);
    }

    return m_conn != nullptr;
}

int ObdBackend::getInt16Prop(const char *path, const char *iface, qint16 propId, bool *ok)
{
    if (ok)
        *ok = false;
    if (!ensureDbus())
        return -1;

    DBusMessage *msg = m_api->message_new_method_call(kVehicleService, path, iface, "get");
    if (!msg)
        return -1;

    int16_t id = propId;
    if (!m_api->message_append_args(msg, DBUS_TYPE_INT16, &id, DBUS_TYPE_INVALID)) {
        m_api->message_unref(msg);
        return -1;
    }

    DBusError err;
    m_api->error_init(&err);
    DBusMessage *reply = m_api->connection_send_with_reply_and_block(
        static_cast<DBusConnection *>(m_conn), msg, 120, &err);
    m_api->message_unref(msg);

    if (m_api->error_is_set(&err) || !reply) {
        m_api->error_free(&err);
        if (reply)
            m_api->message_unref(reply);
        return -1;
    }
    m_api->error_free(&err);

    int32_t outVal = -1;
    DBusError rerr;
    m_api->error_init(&rerr);
    const dbus_bool_t parsed = m_api->message_get_args(reply, &rerr, DBUS_TYPE_INT32, &outVal, DBUS_TYPE_INVALID);
    m_api->error_free(&rerr);
    m_api->message_unref(reply);

    if (!parsed)
        return -1;
    if (ok)
        *ok = true;
    return static_cast<int>(outVal);
}

void ObdBackend::pollDirectDbus()
{
    bool anyOk = false;
    bool ok = false;
    QJsonObject d;

    const int speedRaw = getInt16Prop(kPathInfo, kIfaceInfo, 1, &ok);
    anyOk |= ok;
    d.insert(QStringLiteral("speedKmh"), (ok && speedRaw >= 0) ? (speedRaw / 100.0) : -1.0);
    const int safetyRaw = getInt16Prop(kPathInfo, kIfaceInfo, 2, &ok);
    anyOk |= ok;
    d.insert(QStringLiteral("drivingRestricted"), ok && safetyRaw == 1);

    if (!anyOk) {
        if (m_vehicleConnected) {
            m_vehicleConnected = false;
            emit vehicleChanged();
        }
        return;
    }

    d.insert(QStringLiteral("powerState"), getInt16Prop(kPathSystem, kIfaceSystem, 1, &ok));
    d.insert(QStringLiteral("illumination"), getInt16Prop(kPathSystem, kIfaceSystem, 7, &ok) == 1);
    d.insert(QStringLiteral("ignition"), getInt16Prop(kPathSystem, kIfaceSystem, 8, &ok) == 1);
    d.insert(QStringLiteral("reargear"), getInt16Prop(kPathSystem, kIfaceSystem, 9, &ok) == 1);
    d.insert(QStringLiteral("auxConnected"), getInt16Prop(kPathSystem, kIfaceSystem, 10, &ok) == 1);
    d.insert(QStringLiteral("tempWarning"), qMax(0, getInt16Prop(kPathSystem, kIfaceSystem, 11, &ok)));
    d.insert(QStringLiteral("voltageWarning"), qMax(0, getInt16Prop(kPathSystem, kIfaceSystem, 12, &ok)));
    d.insert(QStringLiteral("micomReady"), getInt16Prop(kPathSystem, kIfaceSystem, 16, &ok) == 1);
    d.insert(QStringLiteral("nightMode"), getInt16Prop(kPathSystem, kIfaceSystem, 21, &ok) == 1);

    d.insert(QStringLiteral("ecoState"), qMax(0, getInt16Prop(kPathEco2, kIfaceEco2, 1, &ok)));
    const int unitCons = qMax(0, getInt16Prop(kPathEco2, kIfaceEco2, 4, &ok));
    d.insert(QStringLiteral("unitConsumption"), unitCons);
    d.insert(QStringLiteral("unitDistance"), qMax(0, getInt16Prop(kPathEco2, kIfaceEco2, 5, &ok)));
    const int avgConsRaw = getInt16Prop(kPathEco2, kIfaceEco2, 6, &ok);
    d.insert(QStringLiteral("avgConsumption"), (ok && avgConsRaw >= 0 && avgConsRaw < 0x3FF) ? (avgConsRaw / 10.0) : -1.0);
    const int tripDistRaw = getInt16Prop(kPathEco2, kIfaceEco2, 7, &ok);
    d.insert(QStringLiteral("tripDistance"), (ok && tripDistRaw >= 0 && tripDistRaw < 0x1FFFF) ? (tripDistRaw / 10.0) : -1.0);
    const int tripConsRaw = getInt16Prop(kPathEco2, kIfaceEco2, 8, &ok);
    d.insert(QStringLiteral("tripConsumption"), (ok && tripConsRaw >= 0 && tripConsRaw < 0x7FFF)
                                                   ? ((unitCons >= 4) ? static_cast<double>(tripConsRaw) : (tripConsRaw / 10.0))
                                                   : -1.0);
    const int avgSpeedRaw = getInt16Prop(kPathEco2, kIfaceEco2, 9, &ok);
    d.insert(QStringLiteral("avgSpeed"), (ok && avgSpeedRaw >= 0 && avgSpeedRaw < 0xFFF) ? (avgSpeedRaw / 10.0) : -1.0);
    const int tripTimeRaw = getInt16Prop(kPathEco2, kIfaceEco2, 10, &ok);
    d.insert(QStringLiteral("tripTimeSec"), (ok && tripTimeRaw >= 0) ? tripTimeRaw : -1);
    const int ecoDistRaw = getInt16Prop(kPathEco2, kIfaceEco2, 11, &ok);
    d.insert(QStringLiteral("ecoDistanceKm"), (ok && ecoDistRaw >= 0) ? (ecoDistRaw / 10.0) : -1.0);

    auto validScore = [](int v) { return (v >= 0 && v <= 100) ? v : -1; };
    d.insert(QStringLiteral("gsiScore"), validScore(getInt16Prop(kPathEco2, kIfaceEco2, 12, &ok)));
    d.insert(QStringLiteral("accelScore"), validScore(getInt16Prop(kPathEco2, kIfaceEco2, 13, &ok)));
    d.insert(QStringLiteral("anticipationScore"), validScore(getInt16Prop(kPathEco2, kIfaceEco2, 14, &ok)));
    d.insert(QStringLiteral("globalScore"), validScore(getInt16Prop(kPathEco2, kIfaceEco2, 15, &ok)));

    const int extTempRaw = getInt16Prop(kPathHvac, kIfaceHvac, 1, &ok);
    const bool extValid = ok && extTempRaw >= 0 && extTempRaw < 0xFF;
    d.insert(QStringLiteral("extTempValid"), extValid);
    d.insert(QStringLiteral("extTempC"), extValid ? (extTempRaw - 40) : 0);
    d.insert(QStringLiteral("hvacRearDefrost"), qMax(0, getInt16Prop(kPathHvac, kIfaceHvac, 3, &ok)));
    d.insert(QStringLiteral("hvacMode"), qMax(0, getInt16Prop(kPathHvac, kIfaceHvac, 4, &ok)));
    d.insert(QStringLiteral("hvacEco"), qMax(0, getInt16Prop(kPathHvac, kIfaceHvac, 8, &ok)));
    d.insert(QStringLiteral("hvacBlower"), qMax(0, getInt16Prop(kPathHvac, kIfaceHvac, 9, &ok)));

    d.insert(QStringLiteral("rvcActive"), getInt16Prop(kPathAdas, kIfaceAdas, 1, &ok) == 1);
    d.insert(QStringLiteral("rvcEnabled"), getInt16Prop(kPathAdas, kIfaceAdas, 3, &ok) == 1);
    d.insert(QStringLiteral("tailgate"), qMax(0, getInt16Prop(kPathAdas, kIfaceAdas, 7, &ok)));
    d.insert(QStringLiteral("upaActive"), getInt16Prop(kPathAdas, kIfaceAdas, 10, &ok) == 1);

    d.insert(QStringLiteral("connected"), true);
    applyVehicleSnapshot(d);
}

// ---------------- Optional external ELM327 scanner ----------------

void ObdBackend::setObdStatusText(const QString &text)
{
    if (m_obdStatusText != text) {
        m_obdStatusText = text;
        emit obdStatusChanged();
    }
}

bool ObdBackend::openSerial(const QString &path)
{
    closeSerial();
    const QByteArray rawPath = path.toUtf8();
    int fd = ::open(rawPath.constData(), O_RDWR | O_NOCTTY | O_NONBLOCK);
    if (fd < 0)
        return false;

    struct termios tty;
    if (::tcgetattr(fd, &tty) == 0) {
        ::cfmakeraw(&tty);
        ::cfsetispeed(&tty, B38400);
        ::cfsetospeed(&tty, B38400);
        tty.c_cflag |= (CLOCAL | CREAD | CS8);
        tty.c_cflag &= ~(PARENB | CSTOPB);
        tty.c_cc[VMIN] = 0;
        tty.c_cc[VTIME] = 1;
        ::tcsetattr(fd, TCSANOW, &tty);
    }
    m_fd = fd;
    return true;
}

void ObdBackend::closeSerial()
{
    if (m_fd >= 0) {
        ::close(m_fd);
        m_fd = -1;
    }
}

QString ObdBackend::sendElmCommand(const QString &cmd, int waitMs)
{
    if (m_fd < 0)
        return QString();

    ::tcflush(m_fd, TCIFLUSH);
    const QByteArray tx = (cmd + QStringLiteral("\r")).toLatin1();
    if (::write(m_fd, tx.constData(), tx.size()) < 0)
        return QString();

    QByteArray rx;
    int elapsed = 0;
    while (elapsed < waitMs) {
        fd_set rfds;
        FD_ZERO(&rfds);
        FD_SET(m_fd, &rfds);
        struct timeval tv;
        tv.tv_sec = 0;
        tv.tv_usec = 30000;
        const int sel = ::select(m_fd + 1, &rfds, 0, 0, &tv);
        if (sel > 0) {
            char buf[256];
            const ssize_t n = ::read(m_fd, buf, sizeof(buf));
            if (n > 0) {
                rx.append(buf, static_cast<int>(n));
                if (rx.contains('>'))
                    break;
            }
        }
        elapsed += 30;
    }
    return QString::fromLatin1(rx).trimmed();
}

bool ObdBackend::parsePidBytes(const QString &raw, const QString &expectedModePid, int *a, int *b)
{
    QString clean = raw;
    clean.remove('>');
    clean.replace('\r', ' ');
    clean.replace('\n', ' ');
    const QStringList tokens = clean.simplified().split(' ');
    for (int i = 0; i + 2 < tokens.size(); ++i) {
        if (tokens.at(i).compare(expectedModePid.left(2), Qt::CaseInsensitive) == 0 &&
            tokens.at(i + 1).compare(expectedModePid.mid(2, 2), Qt::CaseInsensitive) == 0) {
            bool okA = false;
            const int valA = tokens.at(i + 2).toInt(&okA, 16);
            if (!okA)
                return false;
            *a = valA;
            if (b) {
                if (i + 3 >= tokens.size())
                    return false;
                bool okB = false;
                const int valB = tokens.at(i + 3).toInt(&okB, 16);
                if (!okB)
                    return false;
                *b = valB;
            }
            return true;
        }
    }
    return false;
}

void ObdBackend::connectAdapter()
{
    QString chosen;
    const QStringList candidates = QStringList()
        << QStringLiteral("/dev/rfcomm0")
        << QStringLiteral("/dev/ttyUSB0")
        << QStringLiteral("/dev/ttyACM0");
    for (const QString &cand : candidates) {
        if (QFileInfo::exists(cand)) {
            chosen = cand;
            break;
        }
    }

    if (chosen.isEmpty() || !openSerial(chosen)) {
        m_obdConnected = false;
        emit obdConnectionChanged();
        setObdStatusText(QStringLiteral("No se detectó adaptador USB o Bluetooth"));
        return;
    }

    sendElmCommand(QStringLiteral("ATZ"), 500);
    sendElmCommand(QStringLiteral("ATE0"), 150);
    sendElmCommand(QStringLiteral("ATL0"), 150);
    sendElmCommand(QStringLiteral("ATSP0"), 200);

    m_obdConnected = true;
    emit obdConnectionChanged();
    setObdStatusText(QStringLiteral("Adaptador conectado"));
    if (!m_obdTimer.isActive())
        m_obdTimer.start(250);
}

void ObdBackend::disconnectAdapter()
{
    m_obdTimer.stop();
    closeSerial();
    if (m_obdConnected) {
        m_obdConnected = false;
        emit obdConnectionChanged();
    }
    setObdStatusText(QStringLiteral("Sin adaptador conectado"));
}

void ObdBackend::onObdPollTick()
{
    if (!m_obdConnected || m_fd < 0)
        return;

    int a = 0, b = 0;
    switch (m_pollStep % 5) {
    case 0: {
        const QString r = sendElmCommand(QStringLiteral("010C"));
        if (parsePidBytes(r, QStringLiteral("410C"), &a, &b))
            m_rpm = ((a * 256) + b) / 4;
        break;
    }
    case 1: {
        const QString r = sendElmCommand(QStringLiteral("010D"));
        if (parsePidBytes(r, QStringLiteral("410D"), &a))
            m_obdSpeedKmh = a;
        break;
    }
    case 2: {
        const QString r = sendElmCommand(QStringLiteral("0105"));
        if (parsePidBytes(r, QStringLiteral("4105"), &a))
            m_coolantC = a - 40;
        break;
    }
    case 3: {
        const QString r = sendElmCommand(QStringLiteral("0104"));
        if (parsePidBytes(r, QStringLiteral("4104"), &a))
            m_engineLoad = (a * 100) / 255;
        break;
    }
    case 4: {
        QString r = sendElmCommand(QStringLiteral("ATRV"));
        r.remove('>');
        r.remove('V', Qt::CaseInsensitive);
        bool okV = false;
        const double v = r.trimmed().toDouble(&okV);
        if (okV && v > 0.0 && v < 30.0)
            m_voltage = v;
        break;
    }
    }
    ++m_pollStep;
    emit obdTelemetryChanged();
}

void ObdBackend::scanDtc()
{
    if (!m_obdConnected || m_fd < 0) {
        setObdStatusText(QStringLiteral("Conecta un adaptador primero"));
        return;
    }

    QString raw = sendElmCommand(QStringLiteral("03"), 500);
    raw.remove('>');
    raw.replace('\r', ' ');
    raw.replace('\n', ' ');
    const QStringList tokens = raw.simplified().split(' ');
    QStringList found;
    for (int i = 0; i < tokens.size(); ++i) {
        if (tokens.at(i).compare(QStringLiteral("43"), Qt::CaseInsensitive) == 0) {
            for (int j = i + 1; j + 1 < tokens.size(); j += 2) {
                bool ok1 = false, ok2 = false;
                const int b1 = tokens.at(j).toInt(&ok1, 16);
                const int b2 = tokens.at(j + 1).toInt(&ok2, 16);
                if (!ok1 || !ok2 || (b1 == 0 && b2 == 0))
                    continue;
                static const char prefixes[] = { 'P', 'C', 'B', 'U' };
                const char ch = prefixes[(b1 >> 6) & 0x03];
                const int d1 = (b1 >> 4) & 0x03;
                const int d2 = b1 & 0x0F;
                const int d3 = (b2 >> 4) & 0x0F;
                const int d4 = b2 & 0x0F;
                found << QStringLiteral("%1%2%3%4%5")
                             .arg(ch)
                             .arg(d1)
                             .arg(d2, 1, 16)
                             .arg(d3, 1, 16)
                             .arg(d4, 1, 16)
                             .toUpper();
            }
            break;
        }
    }
    m_dtcList = found;
    emit dtcListChanged();
    setObdStatusText(found.isEmpty()
                         ? QStringLiteral("Sin códigos de falla guardados")
                         : QStringLiteral("%1 código(s) encontrados").arg(found.size()));
}

void ObdBackend::clearDtc()
{
    if (!m_obdConnected || m_fd < 0) {
        setObdStatusText(QStringLiteral("Conecta un adaptador primero"));
        return;
    }
    sendElmCommand(QStringLiteral("04"), 400);
    m_dtcList.clear();
    emit dtcListChanged();
    setObdStatusText(QStringLiteral("Códigos de falla borrados"));
}
