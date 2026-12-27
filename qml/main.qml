import QtQuick 2.4
import "qrc:/bavn/qml"

BavnWindow {
    id: root
    accentColor: "#f59e0b"
    accentSoft: "#2a2114"

    property color okColor: "#22c55e"
    property color warnColor: "#f59e0b"
    property color errColor: "#ef4444"

    tabs: [
        { tab: 0, icon: "gauge" },
        { tab: 1, icon: "leaf" },
        { tab: 2, icon: "car" },
        { tab: 3, icon: "wrench" }
    ]

    headerTitle: activeTab === 0 ? "Resumen del vehículo"
               : activeTab === 1 ? "Conducción Eco2"
               : activeTab === 2 ? "Estado del vehículo"
               : "Escáner OBD-II"

    statusText: (activeTab === 3)
                ? (Obd.obdConnected ? "Adaptador listo" : "Opcional")
                : (Obd.vehicleConnected ? "Vehículo en línea" : "Esperando vehículo")

    statusDotColor: (activeTab === 3)
                    ? (Obd.obdConnected ? okColor : mutedInk)
                    : (Obd.vehicleConnected ? okColor : warnColor)

    function fmtNum(val, dec, suffix) {
        if (val < 0)
            return "--"
        var factor = Math.pow(10, dec)
        var rounded = Math.round(val * factor) / factor
        var text = (dec > 0) ? rounded.toFixed(dec) : String(Math.round(val))
        return suffix ? (text + " " + suffix) : text
    }

    function fmtDuration(sec) {
        if (sec < 0)
            return "--:--"
        var s = Math.floor(sec)
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        var r = s % 60
        if (h > 0)
            return h + "h " + (m < 10 ? "0" + m : m) + "m"
        return m + ":" + (r < 10 ? "0" + r : r)
    }

    function hvacModeLabel(mode) {
        if (mode === 1) return "Automático"
        if (mode === 2) return "Eco"
        if (mode === 3) return "Desempañador"
        if (mode === 4) return "Manual"
        if (mode === 5) return "Apagado"
        return "Sin datos"
    }

    function tailgateLabel(state) {
        if (state === 1) return "Cerrado"
        if (state === 2) return "Abierto"
        return "Sin sensor"
    }

    // TAB 0: Resumen
    Item {
        anchors.fill: parent
        visible: root.activeTab === 0

        Row {
            id: topCards
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 158
            spacing: 12

            GlassCard {
                width: (parent.width - 24) * 0.40
                height: parent.height
                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 18
                    spacing: 6
                    Text { font.family: root.face; font.pixelSize: 13; color: root.mutedInk; text: "Velocidad actual" }
                    Row {
                        spacing: 8
                        Text {
                            font.family: root.face; font.pixelSize: 48; font.bold: true; color: root.ink
                            text: (Obd.speedKmh >= 0) ? String(Math.round(Obd.speedKmh)) : "--"
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            font.family: root.face; font.pixelSize: 16; color: root.accentColor; text: "km/h"
                        }
                    }
                    Text {
                        font.family: root.face; font.pixelSize: 12
                        color: Obd.drivingRestricted ? root.warnColor : root.mutedInk
                        text: Obd.drivingRestricted ? "Vehículo en movimiento" : "Detenido"
                    }
                }
            }

            GlassCard {
                width: (parent.width - 24) * 0.34
                height: parent.height
                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 18
                    spacing: 6
                    Text { font.family: root.face; font.pixelSize: 13; color: root.mutedInk; text: "Puntaje Eco2" }
                    Row {
                        spacing: 6
                        Text {
                            font.family: root.face; font.pixelSize: 46; font.bold: true
                            color: Obd.globalScore >= 70 ? root.okColor
                                 : Obd.globalScore >= 0 ? root.accentColor : root.ink
                            text: (Obd.globalScore >= 0) ? String(Obd.globalScore) : "--"
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            font.family: root.face; font.pixelSize: 14; color: root.mutedInk; text: "/ 100"
                        }
                    }
                    Text {
                        font.family: root.face; font.pixelSize: 12; color: root.mutedInk
                        elide: Text.ElideRight; width: parent.width; text: Obd.ecoStateText
                    }
                }
            }

            GlassCard {
                width: (parent.width - 24) * 0.26
                height: parent.height
                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 16
                    spacing: 6
                    Text { font.family: root.face; font.pixelSize: 13; color: root.mutedInk; text: "Temp. exterior" }
                    Text {
                        font.family: root.face; font.pixelSize: 38; font.bold: true; color: root.ink
                        text: Obd.extTempValid ? (Obd.extTempC + " °C") : "-- °C"
                    }
                    Text {
                        font.family: root.face; font.pixelSize: 12
                        color: Obd.ignition ? root.okColor : root.mutedInk
                        text: Obd.ignition ? "Contacto activo" : "Sin contacto"
                    }
                }
            }
        }

        Row {
            id: tripRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: topCards.bottom
            anchors.topMargin: 12
            height: 112
            spacing: 12

            Repeater {
                model: [
                    { label: "Consumo promedio", value: root.fmtNum(Obd.avgConsumption, 1, Obd.consumptionUnitText) },
                    { label: "Distancia del viaje", value: root.fmtNum(Obd.tripDistance, 1, Obd.distanceUnitText) },
                    { label: "Velocidad media", value: root.fmtNum(Obd.avgSpeed, 1, Obd.distanceUnitText + "/h") },
                    { label: "Duración del viaje", value: root.fmtDuration(Obd.tripTimeSec) }
                ]
                GlassCard {
                    width: (tripRow.width - 36) / 4
                    height: tripRow.height
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter; anchors.margins: 14; spacing: 8
                        Text { font.family: root.face; font.pixelSize: 12; color: root.mutedInk; elide: Text.ElideRight; width: parent.width; text: modelData.label }
                        Text { font.family: root.face; font.pixelSize: 22; font.bold: true; color: root.ink; elide: Text.ElideRight; width: parent.width; text: modelData.value }
                    }
                }
            }
        }

        Row {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: tripRow.bottom
            anchors.topMargin: 12
            height: 54
            spacing: 10

            Repeater {
                model: [
                    { title: "Luces", val: Obd.illumination ? "Encendidas" : "Apagadas", active: Obd.illumination, warn: false },
                    { title: "Reversa", val: Obd.reargear ? "Activa" : "No", active: Obd.reargear, warn: false },
                    { title: "Batería", val: Obd.voltageWarning > 0 ? "Voltaje bajo" : "Normal", active: Obd.voltageWarning === 0, warn: Obd.voltageWarning > 0 },
                    { title: "Temperatura", val: Obd.tempWarning === 2 ? "Alta" : (Obd.tempWarning === 1 ? "Baja" : "Normal"), active: Obd.tempWarning === 0, warn: Obd.tempWarning > 0 }
                ]
                GlassCard {
                    width: (parent.width - 30) / 4
                    height: 54
                    radius: 12
                    alert: modelData.warn
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter; anchors.margins: 12; spacing: 2
                        Text { font.family: root.face; font.pixelSize: 11; color: root.mutedInk; text: modelData.title }
                        Text {
                            font.family: root.face; font.pixelSize: 14; font.bold: true
                            color: modelData.warn ? root.errColor : (modelData.active ? root.okColor : root.ink)
                            text: modelData.val
                        }
                    }
                }
            }
        }
    }

    // TAB 1: Driving Eco2
    Item {
        anchors.fill: parent
        visible: root.activeTab === 1

        Row {
            anchors.fill: parent
            spacing: 14

            GlassCard {
                width: parent.width * 0.58
                height: parent.height
                Column {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    Row {
                        width: parent.width
                        Text { font.family: root.face; font.pixelSize: 16; font.bold: true; color: root.ink; text: "Calificación de manejo"; width: parent.width * 0.6 }
                        Text { font.family: root.face; font.pixelSize: 13; color: root.mutedInk; horizontalAlignment: Text.AlignRight; width: parent.width * 0.4; text: Obd.ecoStateText }
                    }

                    Repeater {
                        model: [
                            { label: "Aceleración", score: Obd.accelScore, barColor: "#22c55e" },
                            { label: "Anticipación", score: Obd.anticipationScore, barColor: "#38bdf8" },
                            { label: "Cambio de marchas", score: Obd.gsiScore, barColor: "#f59e0b" }
                        ]
                        Column {
                            width: parent.width
                            spacing: 6
                            Row {
                                width: parent.width
                                Text { width: parent.width * 0.75; font.family: root.face; font.pixelSize: 14; color: root.ink; text: modelData.label }
                                Text {
                                    width: parent.width * 0.25; horizontalAlignment: Text.AlignRight
                                    font.family: root.face; font.pixelSize: 14; font.bold: true; color: root.ink
                                    text: (modelData.score >= 0) ? (modelData.score + " / 100") : "--"
                                }
                            }
                            Rectangle {
                                width: parent.width; height: 12; radius: 6; color: "#1b2634"
                                Rectangle {
                                    height: parent.height; radius: 6; color: modelData.barColor
                                    width: (modelData.score >= 0) ? Math.max(8, parent.width * Math.min(100, modelData.score) / 100.0) : 0
                                }
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: "#1e2a38" }

                    Row {
                        width: parent.width
                        Text { width: parent.width * 0.65; font.family: root.face; font.pixelSize: 14; color: root.mutedInk; text: "Puntaje global Eco2" }
                        Text {
                            width: parent.width * 0.35; horizontalAlignment: Text.AlignRight
                            font.family: root.face; font.pixelSize: 22; font.bold: true; color: root.accentColor
                            text: (Obd.globalScore >= 0) ? (Obd.globalScore + " / 100") : "--"
                        }
                    }
                }
            }

            Column {
                width: parent.width * 0.42 - 14
                height: parent.height
                spacing: 12

                Repeater {
                    model: [
                        { title: "Distancia sin consumo", val: root.fmtNum(Obd.ecoDistanceKm, 1, Obd.distanceUnitText) },
                        { title: "Consumo total del viaje", val: root.fmtNum(Obd.tripConsumption, 1, "") },
                        { title: "Consumo promedio", val: root.fmtNum(Obd.avgConsumption, 1, Obd.consumptionUnitText) },
                        { title: "Distancia total", val: root.fmtNum(Obd.tripDistance, 1, Obd.distanceUnitText) }
                    ]
                    GlassCard {
                        width: parent.width
                        height: (parent.height - 36) / 4
                        Row {
                            anchors.fill: parent; anchors.margins: 16
                            Text { width: parent.width * 0.58; anchors.verticalCenter: parent.verticalCenter; font.family: root.face; font.pixelSize: 13; color: root.mutedInk; wrapMode: Text.WordWrap; text: modelData.title }
                            Text { width: parent.width * 0.42; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; font.family: root.face; font.pixelSize: 18; font.bold: true; color: root.ink; text: modelData.val }
                        }
                    }
                }
            }
        }
    }

    // TAB 2: Estado del vehículo
    Grid {
        anchors.fill: parent
        columns: 2
        rowSpacing: 12
        columnSpacing: 12
        visible: root.activeTab === 2

        Repeater {
            model: [
                { icon: "car", title: "Energía y contacto", main: Obd.powerStateText, sub: Obd.ignition ? "Contacto puesto" : "Contacto apagado", highlight: Obd.ignition, alert: false },
                { icon: Obd.nightMode ? "moon" : "sun", title: "Iluminación y pantalla", main: Obd.illumination ? "Luces encendidas" : "Luces apagadas", sub: Obd.nightMode ? "Modo nocturno activo" : "Modo diurno activo", highlight: Obd.illumination, alert: false },
                { icon: "camera", title: "Reversa y cámara", main: Obd.reargear ? "Marcha atrás engranada" : "Marcha normal", sub: Obd.rvcActive ? "Cámara trasera activa" : (Obd.rvcEnabled ? "Cámara habilitada" : "Cámara en espera"), highlight: Obd.reargear || Obd.rvcActive, alert: false },
                { icon: "alert-triangle", title: "Alertas del sistema", main: (Obd.voltageWarning > 0 || Obd.tempWarning > 0) ? "Revisar alertas" : "Todo normal", sub: "Batería: " + (Obd.voltageWarning > 0 ? "Baja" : "Normal") + " · Temp: " + (Obd.tempWarning === 2 ? "Alta" : (Obd.tempWarning === 1 ? "Baja" : "Normal")), highlight: false, alert: (Obd.voltageWarning > 0 || Obd.tempWarning > 0) },
                { icon: "shield-check", title: "Baúl y sensores", main: "Baúl: " + root.tailgateLabel(Obd.tailgate), sub: Obd.upaActive ? "Sensores de parqueo activos" : "Sensores en espera", highlight: Obd.tailgate === 2 || Obd.upaActive, alert: false },
                { icon: "thermometer", title: "Climatización y exterior", main: Obd.extTempValid ? ("Exterior: " + Obd.extTempC + " °C") : "Exterior: -- °C", sub: "Clima: " + root.hvacModeLabel(Obd.hvacMode) + (Obd.hvacRearDefrost === 1 ? " · Desempañador ON" : ""), highlight: false, alert: false }
            ]
            GlassCard {
                width: (parent.width - 12) / 2
                height: (parent.height - 24) / 3
                alert: modelData.alert
                Row {
                    anchors.fill: parent; anchors.margins: 14; spacing: 12
                    BavnIcon {
                        name: modelData.icon
                        size: 22
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.alert ? root.errColor : (modelData.highlight ? root.accentColor : root.mutedInk)
                    }
                    Column {
                        width: parent.width - 34
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text { font.family: root.face; font.pixelSize: 12; color: root.mutedInk; text: modelData.title }
                        Text { font.family: root.face; font.pixelSize: 17; font.bold: true; color: modelData.alert ? root.errColor : (modelData.highlight ? root.accentColor : root.ink); elide: Text.ElideRight; width: parent.width; text: modelData.main }
                        Text { font.family: root.face; font.pixelSize: 12; color: root.mutedInk; elide: Text.ElideRight; width: parent.width; text: modelData.sub }
                    }
                }
            }
        }
    }

    // TAB 3: Escáner OBD-II opcional
    Item {
        anchors.fill: parent
        visible: root.activeTab === 3

        Column {
            anchors.fill: parent
            spacing: 12

            GlassCard {
                width: parent.width
                height: 64
                Row {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        width: parent.width - 360
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: root.face
                        font.pixelSize: 14
                        color: root.ink
                        elide: Text.ElideRight
                        text: Obd.obdStatusText
                    }

                    ActionButton {
                        width: 120
                        anchors.verticalCenter: parent.verticalCenter
                        variant: Obd.obdConnected ? "danger" : "primary"
                        accentColor: root.okColor
                        text: Obd.obdConnected ? "Desconectar" : "Conectar"
                        onClicked: Obd.obdConnected ? Obd.disconnectAdapter() : Obd.connectAdapter()
                    }

                    ActionButton {
                        width: 112
                        anchors.verticalCenter: parent.verticalCenter
                        variant: Obd.obdConnected ? "primary" : "secondary"
                        accentColor: root.accentColor
                        enabled: Obd.obdConnected
                        text: "Leer fallas"
                        onClicked: Obd.scanDtc()
                    }

                    ActionButton {
                        width: 96
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "trash-2"
                        enabled: Obd.obdConnected
                        text: "Borrar"
                        onClicked: Obd.clearDtc()
                    }
                }
            }

            Row {
                width: parent.width
                height: parent.height - 76
                spacing: 12

                Grid {
                    width: parent.width * 0.52
                    height: parent.height
                    columns: 2
                    rowSpacing: 12
                    columnSpacing: 12

                    Repeater {
                        model: [
                            { label: "Revoluciones", val: Obd.obdConnected ? (Obd.rpm + " RPM") : "--" },
                            { label: "Refrigerante", val: Obd.obdConnected ? (Obd.coolantC + " °C") : "--" },
                            { label: "Carga motor", val: Obd.obdConnected ? (Obd.engineLoad + " %") : "--" },
                            { label: "Batería", val: Obd.obdConnected ? (Obd.voltage.toFixed(1) + " V") : "--" }
                        ]
                        GlassCard {
                            width: (parent.width - 12) / 2
                            height: (parent.height - 12) / 2
                            Column {
                                anchors.left: parent.left; anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter; anchors.margins: 14; spacing: 6
                                Text { font.family: root.face; font.pixelSize: 12; color: root.mutedInk; text: modelData.label }
                                Text { font.family: root.face; font.pixelSize: 24; font.bold: true; color: root.ink; text: modelData.val }
                            }
                        }
                    }
                }

                GlassCard {
                    width: parent.width * 0.48 - 12
                    height: parent.height
                    Column {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8

                        Text { font.family: root.face; font.pixelSize: 14; font.bold: true; color: root.ink; text: "Códigos de falla" }

                        Text {
                            visible: Obd.dtcList.length === 0
                            font.family: root.face
                            font.pixelSize: 13
                            color: root.mutedInk
                            wrapMode: Text.WordWrap
                            width: parent.width
                            text: Obd.obdConnected
                                  ? "No hay códigos de falla registrados."
                                  : "Conecta un adaptador OBD-II USB o Bluetooth para leer datos de motor y códigos de falla."
                        }

                        ListView {
                            visible: Obd.dtcList.length > 0
                            width: parent.width
                            height: parent.height - 32
                            clip: true
                            model: Obd.dtcList
                            spacing: 6
                            delegate: Rectangle {
                                width: parent ? parent.width : 200
                                height: 36
                                radius: 8
                                color: "#221819"
                                border.width: 1
                                border.color: "#522327"
                                Text {
                                    anchors.left: parent.left; anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.family: root.face; font.pixelSize: 14; font.bold: true; color: root.errColor; text: modelData
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
