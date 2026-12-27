#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>

#include "BavnApp.h"
#include "ObdBackend.h"

int main(int argc, char **argv)
{
    return BavnApp::run(
        argc, argv, 1503000,
        QUrl(QStringLiteral("qrc:/qml/main.qml")),
        [](QQmlApplicationEngine *engine, BavnBridge *bridge) {
            ObdBackend *backend = new ObdBackend(engine);
            QObject::connect(bridge, &BavnBridge::surfaceShown, backend, &ObdBackend::refreshVehicle);
            engine->rootContext()->setContextProperty(QStringLiteral("Obd"), backend);
        });
}
