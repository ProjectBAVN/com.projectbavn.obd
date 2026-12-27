#ifndef OBD_BACKEND_H
#define OBD_BACKEND_H

#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>

class QLocalSocket;
class QTcpSocket;

class ObdBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int repaintTick READ repaintTick NOTIFY repaintTickChanged)
    Q_PROPERTY(int topInset READ topInset NOTIFY topInsetChanged)

    // Internal vehicle bus telemetry
    Q_PROPERTY(bool vehicleConnected READ vehicleConnected NOTIFY vehicleChanged)
    Q_PROPERTY(bool micomReady READ micomReady NOTIFY vehicleChanged)
    Q_PROPERTY(double speedKmh READ speedKmh NOTIFY vehicleChanged)
    Q_PROPERTY(bool drivingRestricted READ drivingRestricted NOTIFY vehicleChanged)
    Q_PROPERTY(int powerState READ powerState NOTIFY vehicleChanged)
    Q_PROPERTY(QString powerStateText READ powerStateText NOTIFY vehicleChanged)
    Q_PROPERTY(bool ignition READ ignition NOTIFY vehicleChanged)
    Q_PROPERTY(bool reargear READ reargear NOTIFY vehicleChanged)
    Q_PROPERTY(bool illumination READ illumination NOTIFY vehicleChanged)
    Q_PROPERTY(bool auxConnected READ auxConnected NOTIFY vehicleChanged)
    Q_PROPERTY(bool nightMode READ nightMode NOTIFY vehicleChanged)
    Q_PROPERTY(int tempWarning READ tempWarning NOTIFY vehicleChanged)
    Q_PROPERTY(int voltageWarning READ voltageWarning NOTIFY vehicleChanged)

    // Driving Eco2
    Q_PROPERTY(int ecoState READ ecoState NOTIFY vehicleChanged)
    Q_PROPERTY(QString ecoStateText READ ecoStateText NOTIFY vehicleChanged)
    Q_PROPERTY(int globalScore READ globalScore NOTIFY vehicleChanged)
    Q_PROPERTY(int gsiScore READ gsiScore NOTIFY vehicleChanged)
    Q_PROPERTY(int accelScore READ accelScore NOTIFY vehicleChanged)
    Q_PROPERTY(int anticipationScore READ anticipationScore NOTIFY vehicleChanged)
    Q_PROPERTY(double avgConsumption READ avgConsumption NOTIFY vehicleChanged)
    Q_PROPERTY(QString consumptionUnitText READ consumptionUnitText NOTIFY vehicleChanged)
    Q_PROPERTY(double tripDistance READ tripDistance NOTIFY vehicleChanged)
    Q_PROPERTY(QString distanceUnitText READ distanceUnitText NOTIFY vehicleChanged)
    Q_PROPERTY(double tripConsumption READ tripConsumption NOTIFY vehicleChanged)
    Q_PROPERTY(double avgSpeed READ avgSpeed NOTIFY vehicleChanged)
    Q_PROPERTY(int tripTimeSec READ tripTimeSec NOTIFY vehicleChanged)
    Q_PROPERTY(double ecoDistanceKm READ ecoDistanceKm NOTIFY vehicleChanged)

    // Climate & ADAS
    Q_PROPERTY(bool extTempValid READ extTempValid NOTIFY vehicleChanged)
    Q_PROPERTY(int extTempC READ extTempC NOTIFY vehicleChanged)
    Q_PROPERTY(int hvacMode READ hvacMode NOTIFY vehicleChanged)
    Q_PROPERTY(int hvacEco READ hvacEco NOTIFY vehicleChanged)
    Q_PROPERTY(int hvacBlower READ hvacBlower NOTIFY vehicleChanged)
    Q_PROPERTY(int hvacRearDefrost READ hvacRearDefrost NOTIFY vehicleChanged)
    Q_PROPERTY(bool rvcActive READ rvcActive NOTIFY vehicleChanged)
    Q_PROPERTY(bool rvcEnabled READ rvcEnabled NOTIFY vehicleChanged)
    Q_PROPERTY(int tailgate READ tailgate NOTIFY vehicleChanged)
    Q_PROPERTY(bool upaActive READ upaActive NOTIFY vehicleChanged)

    // Optional external ELM327 scanner
    Q_PROPERTY(bool obdConnected READ obdConnected NOTIFY obdConnectionChanged)
    Q_PROPERTY(QString obdStatusText READ obdStatusText NOTIFY obdStatusChanged)
    Q_PROPERTY(int rpm READ rpm NOTIFY obdTelemetryChanged)
    Q_PROPERTY(int obdSpeedKmh READ obdSpeedKmh NOTIFY obdTelemetryChanged)
    Q_PROPERTY(int coolantC READ coolantC NOTIFY obdTelemetryChanged)
    Q_PROPERTY(double voltage READ voltage NOTIFY obdTelemetryChanged)
    Q_PROPERTY(int engineLoad READ engineLoad NOTIFY obdTelemetryChanged)
    Q_PROPERTY(QStringList dtcList READ dtcList NOTIFY dtcListChanged)

public:
    explicit ObdBackend(QObject *parent = nullptr);
    ~ObdBackend() override;

    int repaintTick() const { return m_repaintTick; }
    int topInset() const { return m_topInset; }

    bool vehicleConnected() const { return m_vehicleConnected; }
    bool micomReady() const { return m_micomReady; }
    double speedKmh() const { return m_speedKmh; }
    bool drivingRestricted() const { return m_drivingRestricted; }
    int powerState() const { return m_powerState; }
    QString powerStateText() const;
    bool ignition() const { return m_ignition; }
    bool reargear() const { return m_reargear; }
    bool illumination() const { return m_illumination; }
    bool auxConnected() const { return m_auxConnected; }
    bool nightMode() const { return m_nightMode; }
    int tempWarning() const { return m_tempWarning; }
    int voltageWarning() const { return m_voltageWarning; }

    int ecoState() const { return m_ecoState; }
    QString ecoStateText() const;
    int globalScore() const { return m_globalScore; }
    int gsiScore() const { return m_gsiScore; }
    int accelScore() const { return m_accelScore; }
    int anticipationScore() const { return m_anticipationScore; }
    double avgConsumption() const { return m_avgConsumption; }
    QString consumptionUnitText() const;
    double tripDistance() const { return m_tripDistance; }
    QString distanceUnitText() const;
    double tripConsumption() const { return m_tripConsumption; }
    double avgSpeed() const { return m_avgSpeed; }
    int tripTimeSec() const { return m_tripTimeSec; }
    double ecoDistanceKm() const { return m_ecoDistanceKm; }

    bool extTempValid() const { return m_extTempValid; }
    int extTempC() const { return m_extTempC; }
    int hvacMode() const { return m_hvacMode; }
    int hvacEco() const { return m_hvacEco; }
    int hvacBlower() const { return m_hvacBlower; }
    int hvacRearDefrost() const { return m_hvacRearDefrost; }
    bool rvcActive() const { return m_rvcActive; }
    bool rvcEnabled() const { return m_rvcEnabled; }
    int tailgate() const { return m_tailgate; }
    bool upaActive() const { return m_upaActive; }

    bool obdConnected() const { return m_obdConnected; }
    QString obdStatusText() const { return m_obdStatusText; }
    int rpm() const { return m_rpm; }
    int obdSpeedKmh() const { return m_obdSpeedKmh; }
    int coolantC() const { return m_coolantC; }
    double voltage() const { return m_voltage; }
    int engineLoad() const { return m_engineLoad; }
    QStringList dtcList() const { return m_dtcList; }

    void notifySurfaceShown();

    Q_INVOKABLE void refreshVehicle();
    Q_INVOKABLE void connectAdapter();
    Q_INVOKABLE void disconnectAdapter();
    Q_INVOKABLE void scanDtc();
    Q_INVOKABLE void clearDtc();

signals:
    void repaintTickChanged();
    void topInsetChanged();
    void vehicleChanged();
    void obdConnectionChanged();
    void obdStatusChanged();
    void obdTelemetryChanged();
    void dtcListChanged();

private slots:
    void onVehiclePollTick();
    void onObdPollTick();

private:
    void requestShellVehicle();
    void applyVehicleSnapshot(const QJsonObject &d);
    void pollDirectDbus();
    bool ensureDbus();
    int getInt16Prop(const char *path, const char *iface, qint16 propId, bool *ok);

    bool openSerial(const QString &path);
    void closeSerial();
    QString sendElmCommand(const QString &cmd, int waitMs = 160);
    bool parsePidBytes(const QString &raw, const QString &expectedModePid, int *a, int *b = nullptr);
    void setObdStatusText(const QString &text);

    int m_repaintTick = 0;
    int m_topInset = 0;

    // Vehicle bus state
    bool m_vehicleConnected = false;
    bool m_micomReady = false;
    double m_speedKmh = -1.0;
    bool m_drivingRestricted = false;
    int m_powerState = -1;
    bool m_ignition = false;
    bool m_reargear = false;
    bool m_illumination = false;
    bool m_auxConnected = false;
    bool m_nightMode = false;
    int m_tempWarning = 0;
    int m_voltageWarning = 0;

    int m_ecoState = 0;
    int m_unitConsumption = 0;
    int m_unitDistance = 0;
    int m_globalScore = -1;
    int m_gsiScore = -1;
    int m_accelScore = -1;
    int m_anticipationScore = -1;
    double m_avgConsumption = -1.0;
    double m_tripDistance = -1.0;
    double m_tripConsumption = -1.0;
    double m_avgSpeed = -1.0;
    int m_tripTimeSec = -1;
    double m_ecoDistanceKm = -1.0;

    bool m_extTempValid = false;
    int m_extTempC = 0;
    int m_hvacMode = 0;
    int m_hvacEco = 0;
    int m_hvacBlower = 0;
    int m_hvacRearDefrost = 0;
    bool m_rvcActive = false;
    bool m_rvcEnabled = false;
    int m_tailgate = 0;
    bool m_upaActive = false;

    bool m_ipcBusy = false;
    QTimer m_vehicleTimer;

    // Direct D-Bus fallback
    struct DbusApi;
    DbusApi *m_api = nullptr;
    void *m_lib = nullptr;
    void *m_conn = nullptr;

    // Optional ELM327 scanner
    bool m_obdConnected = false;
    QString m_obdStatusText;
    int m_rpm = 0;
    int m_obdSpeedKmh = 0;
    int m_coolantC = 0;
    double m_voltage = 0.0;
    int m_engineLoad = 0;
    QStringList m_dtcList;
    int m_fd = -1;
    int m_pollStep = 0;
    QTimer m_obdTimer;
};

#endif // OBD_BACKEND_H
