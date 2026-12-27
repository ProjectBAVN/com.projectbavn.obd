import QtQuick 2.4
import QtQuick.Window 2.0

Window {
    id: root
    width: 800
    height: 480
    visible: true
    flags: Qt.FramelessWindowHint
    color: "transparent"

    property color ink: "#edf4f3"
    property color mutedInk: "#8a9ba8"
    property color accent: "#f59e0b"
    property color accentSoft: "#2a2114"
    property color okColor: "#22c55e"
    property color warnColor: "#f59e0b"
    property color errColor: "#ef4444"
    property color glass: "#121b26"
    property color glassBorder: "#1e2a38"
    property string face: "Tahoma"
    property int activeTab: 0 // 0 = Resumen, 1 = Eco2, 2 = Vehiculo, 3 = Escaner OBD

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

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: Obd.topInset
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b1017" }
            GradientStop { position: 1.0; color: "#131c27" }
        }

        // Left CarPlay-style vertical dock (68px)
        Rectangle {
            id: dock
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 68
            color: "#0e151f"

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: root.glassBorder
            }

            Column {
                anchors.top: parent.top
                anchors.topMargin: 16
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14

                // Home / Launcher
                Item {
                    width: 68
                    height: 48
                    Rectangle {
                        width: 44
                        height: 44
                        radius: 13
                        anchors.centerIn: parent
                        color: homeHit.pressed ? "#1c2c3b" : "transparent"
                        Canvas {
                            width: 22
                            height: 22
                            anchors.centerIn: parent
                            property int repaintTick: Obd.repaintTick
                            onRepaintTickChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.fillStyle = "#8a9ba8"
                                ctx.fillRect(2, 2, 7, 7)
                                ctx.fillRect(13, 2, 7, 7)
                                ctx.fillRect(2, 13, 7, 7)
                                ctx.fillRect(13, 13, 7, 7)
                            }
                        }
                    }
                    MouseArea {
                        id: homeHit
                        anchors.fill: parent
                        onClicked: AppBridge.returnToLauncher()
                    }
                }

                // Navigation tabs: Resumen (0), Eco2 (1), Vehiculo (2), Escaner OBD (3)
                Repeater {
                    model: [
                        { tab: 0, kind: "gauge" },
                        { tab: 1, kind: "leaf" },
                        { tab: 2, kind: "car" },
                        { tab: 3, kind: "scan" }
                    ]
                    Item {
                        width: 68
                        height: 48
                        property bool active: root.activeTab === modelData.tab

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 24
                            radius: 2
                            color: root.accent
                            visible: parent.active
                        }

                        Rectangle {
                            width: 44
                            height: 44
                            radius: 13
                            anchors.centerIn: parent
                            color: parent.active ? root.accentSoft : (tabHit.pressed ? "#182432" : "transparent")

                            Canvas {
                                width: 22
                                height: 22
                                anchors.centerIn: parent
                                property bool isActive: parent.parent.active
                                property string kind: modelData.kind
                                property int repaintTick: Obd.repaintTick
                                onIsActiveChanged: requestPaint()
                                onRepaintTickChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    var c = isActive ? "#f59e0b" : "#8a9ba8"
                                    ctx.strokeStyle = c
                                    ctx.fillStyle = c
                                    ctx.lineWidth = 1.9
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"

                                    if (kind === "gauge") {
                                        ctx.beginPath()
                                        ctx.arc(11, 13, 8, Math.PI * 0.85, Math.PI * 2.15, false)
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.moveTo(11, 13)
                                        ctx.lineTo(16, 8)
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.arc(11, 13, 1.8, 0, Math.PI * 2)
                                        ctx.fill()
                                    } else if (kind === "leaf") {
                                        ctx.beginPath()
                                        ctx.moveTo(18, 4)
                                        ctx.quadraticCurveTo(6, 4, 5, 16)
                                        ctx.quadraticCurveTo(17, 16, 18, 4)
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.moveTo(4, 18)
                                        ctx.lineTo(13, 9)
                                        ctx.stroke()
                                    } else if (kind === "car") {
                                        ctx.beginPath()
                                        ctx.moveTo(4, 12)
                                        ctx.lineTo(6, 7)
                                        ctx.lineTo(16, 7)
                                        ctx.lineTo(18, 12)
                                        ctx.lineTo(19, 12)
                                        ctx.lineTo(19, 16)
                                        ctx.lineTo(3, 16)
                                        ctx.lineTo(3, 12)
                                        ctx.closePath()
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.arc(6.5, 16.5, 1.6, 0, Math.PI * 2)
                                        ctx.arc(15.5, 16.5, 1.6, 0, Math.PI * 2)
                                        ctx.fill()
                                    } else {
                                        ctx.beginPath()
                                        ctx.arc(10, 10, 6, 0, Math.PI * 2)
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.moveTo(14.5, 14.5)
                                        ctx.lineTo(19, 19)
                                        ctx.stroke()
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: tabHit
                            anchors.fill: parent
                            onClicked: root.activeTab = modelData.tab
                        }
                    }
                }
            }
        }

        // Main content area
        Item {
            anchors.left: dock.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 18

            // Header bar
            Item {
                id: headerBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 36

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: root.face
                    font.pixelSize: 20
                    font.bold: true
                    color: root.ink
                    text: root.activeTab === 0 ? "Resumen del vehículo"
                        : root.activeTab === 1 ? "Conducción Eco2"
                        : root.activeTab === 2 ? "Estado del vehículo"
                        : "Escáner OBD-II"
                }

                // Connection status pill
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    width: statusRow.width + 20
                    radius: 14
                    color: root.glass
                    border.width: 1
                    border.color: root.glassBorder

                    Row {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: 7
                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: (root.activeTab === 3)
                                   ? (Obd.obdConnected ? root.okColor : root.mutedInk)
                                   : (Obd.vehicleConnected ? root.okColor : root.warnColor)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            font.family: root.face
                            font.pixelSize: 12
                            color: root.ink
                            text: (root.activeTab === 3)
                                  ? (Obd.obdConnected ? "Adaptador listo" : "Opcional")
                                  : (Obd.vehicleConnected ? "Vehículo en línea" : "Esperando vehículo")
                        }
                    }
                }
            }

            // TAB 0: Resumen
            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: headerBar.bottom
                anchors.topMargin: 12
                anchors.bottom: parent.bottom
                visible: root.activeTab === 0

                // Top row: Speed + Eco2 Score + External Temp
                Row {
                    id: topCards
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 158
                    spacing: 12

                    // Velocidad
                    Rectangle {
                        width: (parent.width - 24) * 0.40
                        height: parent.height
                        radius: 14
                        color: root.glass
                        border.width: 1
                        border.color: root.glassBorder

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 18
                            spacing: 6

                            Text {
                                font.family: root.face
                                font.pixelSize: 13
                                color: root.mutedInk
                                text: "Velocidad actual"
                            }
                            Row {
                                spacing: 8
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 48
                                    font.bold: true
                                    color: root.ink
                                    text: (Obd.speedKmh >= 0) ? String(Math.round(Obd.speedKmh)) : "--"
                                }
                                Text {
                                    anchors.baseline: parent.children[0].baseline
                                    font.family: root.face
                                    font.pixelSize: 16
                                    color: root.accent
                                    text: "km/h"
                                }
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 12
                                color: Obd.drivingRestricted ? root.warnColor : root.mutedInk
                                text: Obd.drivingRestricted ? "Vehículo en movimiento" : "Detenido"
                            }
                        }
                    }

                    // Eco2 Global Score
                    Rectangle {
                        width: (parent.width - 24) * 0.34
                        height: parent.height
                        radius: 14
                        color: root.glass
                        border.width: 1
                        border.color: root.glassBorder

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 18
                            spacing: 6

                            Text {
                                font.family: root.face
                                font.pixelSize: 13
                                color: root.mutedInk
                                text: "Puntaje Eco2"
                            }
                            Row {
                                spacing: 6
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 46
                                    font.bold: true
                                    color: Obd.globalScore >= 70 ? root.okColor
                                         : Obd.globalScore >= 0 ? root.accent : root.ink
                                    text: (Obd.globalScore >= 0) ? String(Obd.globalScore) : "--"
                                }
                                Text {
                                    anchors.baseline: parent.children[0].baseline
                                    font.family: root.face
                                    font.pixelSize: 14
                                    color: root.mutedInk
                                    text: "/ 100"
                                }
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 12
                                color: root.mutedInk
                                elide: Text.ElideRight
                                width: parent.width
                                text: Obd.ecoStateText
                            }
                        }
                    }

                    // Temperatura exterior & Contacto
                    Rectangle {
                        width: (parent.width - 24) * 0.26
                        height: parent.height
                        radius: 14
                        color: root.glass
                        border.width: 1
                        border.color: root.glassBorder

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 16
                            spacing: 6

                            Text {
                                font.family: root.face
                                font.pixelSize: 13
                                color: root.mutedInk
                                text: "Temp. exterior"
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 38
                                font.bold: true
                                color: root.ink
                                text: Obd.extTempValid ? (Obd.extTempC + " °C") : "-- °C"
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 12
                                color: Obd.ignition ? root.okColor : root.mutedInk
                                text: Obd.ignition ? "Contacto activo" : "Sin contacto"
                            }
                        }
                    }
                }

                // Middle row: Trip stats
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
                            {
                                label: "Consumo promedio",
                                value: root.fmtNum(Obd.avgConsumption, 1, Obd.consumptionUnitText)
                            },
                            {
                                label: "Distancia del viaje",
                                value: root.fmtNum(Obd.tripDistance, 1, Obd.distanceUnitText)
                            },
                            {
                                label: "Velocidad media",
                                value: root.fmtNum(Obd.avgSpeed, 1, Obd.distanceUnitText + "/h")
                            },
                            {
                                label: "Duración del viaje",
                                value: root.fmtDuration(Obd.tripTimeSec)
                            }
                        ]
                        Rectangle {
                            width: (tripRow.width - 36) / 4
                            height: tripRow.height
                            radius: 14
                            color: root.glass
                            border.width: 1
                            border.color: root.glassBorder

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 14
                                spacing: 8
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 12
                                    color: root.mutedInk
                                    elide: Text.ElideRight
                                    width: parent.width
                                    text: modelData.label
                                }
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 22
                                    font.bold: true
                                    color: root.ink
                                    elide: Text.ElideRight
                                    width: parent.width
                                    text: modelData.value
                                }
                            }
                        }
                    }
                }

                // Bottom quick status chips
                Row {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: tripRow.bottom
                    anchors.topMargin: 12
                    height: 54
                    spacing: 10

                    Repeater {
                        model: [
                            {
                                title: "Luces",
                                val: Obd.illumination ? "Encendidas" : "Apagadas",
                                active: Obd.illumination,
                                warn: false
                            },
                            {
                                title: "Reversa",
                                val: Obd.reargear ? "Activa" : "No",
                                active: Obd.reargear,
                                warn: false
                            },
                            {
                                title: "Batería",
                                val: Obd.voltageWarning > 0 ? "Voltaje bajo" : "Normal",
                                active: Obd.voltageWarning === 0,
                                warn: Obd.voltageWarning > 0
                            },
                            {
                                title: "Temperatura",
                                val: Obd.tempWarning === 2 ? "Alta" : (Obd.tempWarning === 1 ? "Baja" : "Normal"),
                                active: Obd.tempWarning === 0,
                                warn: Obd.tempWarning > 0
                            }
                        ]
                        Rectangle {
                            width: (parent.width - 30) / 4
                            height: 54
                            radius: 12
                            color: modelData.warn ? "#2d1618" : root.glass
                            border.width: 1
                            border.color: modelData.warn ? root.errColor : root.glassBorder

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 12
                                spacing: 2
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 11
                                    color: root.mutedInk
                                    text: modelData.title
                                }
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 14
                                    font.bold: true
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
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: headerBar.bottom
                anchors.topMargin: 12
                anchors.bottom: parent.bottom
                visible: root.activeTab === 1

                Row {
                    anchors.fill: parent
                    spacing: 14

                    // Left: Score bars
                    Rectangle {
                        width: parent.width * 0.58
                        height: parent.height
                        radius: 14
                        color: root.glass
                        border.width: 1
                        border.color: root.glassBorder

                        Column {
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 16

                            Row {
                                width: parent.width
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 16
                                    font.bold: true
                                    color: root.ink
                                    text: "Calificación de manejo"
                                    width: parent.width * 0.6
                                }
                                Text {
                                    font.family: root.face
                                    font.pixelSize: 13
                                    color: root.mutedInk
                                    horizontalAlignment: Text.AlignRight
                                    width: parent.width * 0.4
                                    text: Obd.ecoStateText
                                }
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
                                        Text {
                                            width: parent.width * 0.75
                                            font.family: root.face
                                            font.pixelSize: 14
                                            color: root.ink
                                            text: modelData.label
                                        }
                                        Text {
                                            width: parent.width * 0.25
                                            horizontalAlignment: Text.AlignRight
                                            font.family: root.face
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: root.ink
                                            text: (modelData.score >= 0) ? (modelData.score + " / 100") : "--"
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: 12
                                        radius: 6
                                        color: "#1b2634"
                                        Rectangle {
                                            height: parent.height
                                            radius: 6
                                            color: modelData.barColor
                                            width: (modelData.score >= 0)
                                                   ? Math.max(8, parent.width * Math.min(100, modelData.score) / 100.0)
                                                   : 0
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: root.glassBorder
                            }

                            Row {
                                width: parent.width
                                Text {
                                    width: parent.width * 0.65
                                    font.family: root.face
                                    font.pixelSize: 14
                                    color: root.mutedInk
                                    text: "Puntaje global Eco2"
                                }
                                Text {
                                    width: parent.width * 0.35
                                    horizontalAlignment: Text.AlignRight
                                    font.family: root.face
                                    font.pixelSize: 22
                                    font.bold: true
                                    color: root.accent
                                    text: (Obd.globalScore >= 0) ? (Obd.globalScore + " / 100") : "--"
                                }
                            }
                        }
                    }

                    // Right: Trip efficiency metrics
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
                            Rectangle {
                                width: parent.width
                                height: (parent.height - 36) / 4
                                radius: 14
                                color: root.glass
                                border.width: 1
                                border.color: root.glassBorder

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    Text {
                                        width: parent.width * 0.58
                                        anchors.verticalCenter: parent.verticalCenter
                                        font.family: root.face
                                        font.pixelSize: 13
                                        color: root.mutedInk
                                        wrapMode: Text.WordWrap
                                        text: modelData.title
                                    }
                                    Text {
                                        width: parent.width * 0.42
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        font.family: root.face
                                        font.pixelSize: 18
                                        font.bold: true
                                        color: root.ink
                                        text: modelData.val
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // TAB 2: Estado del vehículo
            Grid {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: headerBar.bottom
                anchors.topMargin: 12
                anchors.bottom: parent.bottom
                columns: 2
                rowSpacing: 12
                columnSpacing: 12
                visible: root.activeTab === 2

                Repeater {
                    model: [
                        {
                            title: "Energía y contacto",
                            main: Obd.powerStateText,
                            sub: Obd.ignition ? "Contacto puesto" : "Contacto apagado",
                            highlight: Obd.ignition
                        },
                        {
                            title: "Iluminación y pantalla",
                            main: Obd.illumination ? "Luces encendidas" : "Luces apagadas",
                            sub: Obd.nightMode ? "Modo nocturno activo" : "Modo diurno activo",
                            highlight: Obd.illumination
                        },
                        {
                            title: "Reversa y cámara",
                            main: Obd.reargear ? "Marcha atrás engranada" : "Marcha normal",
                            sub: Obd.rvcActive ? "Cámara trasera activa" : (Obd.rvcEnabled ? "Cámara habilitada" : "Cámara en espera"),
                            highlight: Obd.reargear || Obd.rvcActive
                        },
                        {
                            title: "Alertas del sistema",
                            main: (Obd.voltageWarning > 0 || Obd.tempWarning > 0) ? "Revisar alertas" : "Todo normal",
                            sub: "Batería: " + (Obd.voltageWarning > 0 ? "Baja" : "Normal") + " · Temp: " + (Obd.tempWarning === 2 ? "Alta" : (Obd.tempWarning === 1 ? "Baja" : "Normal")),
                            highlight: false,
                            alert: (Obd.voltageWarning > 0 || Obd.tempWarning > 0)
                        },
                        {
                            title: "Baúl y sensores",
                            main: "Baúl: " + root.tailgateLabel(Obd.tailgate),
                            sub: Obd.upaActive ? "Sensores de parqueo activos" : "Sensores en espera",
                            highlight: Obd.tailgate === 2 || Obd.upaActive
                        },
                        {
                            title: "Climatización y exterior",
                            main: Obd.extTempValid ? ("Exterior: " + Obd.extTempC + " °C") : "Exterior: -- °C",
                            sub: "Clima: " + root.hvacModeLabel(Obd.hvacMode) + (Obd.hvacRearDefrost === 1 ? " · Desempañador ON" : ""),
                            highlight: false
                        }
                    ]
                    Rectangle {
                        width: (parent.width - 12) / 2
                        height: (parent.height - 24) / 3
                        radius: 14
                        color: modelData.alert ? "#2d1618" : root.glass
                        border.width: 1
                        border.color: modelData.alert ? root.errColor : root.glassBorder

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 16
                            spacing: 6

                            Text {
                                font.family: root.face
                                font.pixelSize: 12
                                color: root.mutedInk
                                text: modelData.title
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 18
                                font.bold: true
                                color: modelData.alert ? root.errColor : (modelData.highlight ? root.accent : root.ink)
                                elide: Text.ElideRight
                                width: parent.width
                                text: modelData.main
                            }
                            Text {
                                font.family: root.face
                                font.pixelSize: 12
                                color: root.mutedInk
                                elide: Text.ElideRight
                                width: parent.width
                                text: modelData.sub
                            }
                        }
                    }
                }
            }

            // TAB 3: Escáner OBD-II opcional
            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: headerBar.bottom
                anchors.topMargin: 12
                anchors.bottom: parent.bottom
                visible: root.activeTab === 3

                Column {
                    anchors.fill: parent
                    spacing: 12

                    // Action bar
                    Rectangle {
                        width: parent.width
                        height: 64
                        radius: 14
                        color: root.glass
                        border.width: 1
                        border.color: root.glassBorder

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            Text {
                                width: parent.width - 370
                                anchors.verticalCenter: parent.verticalCenter
                                font.family: root.face
                                font.pixelSize: 14
                                color: root.ink
                                elide: Text.ElideRight
                                text: Obd.obdStatusText
                            }

                            Rectangle {
                                width: 120
                                height: 40
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: Obd.obdConnected ? "#2e1a1a" : "#1f3225"
                                border.width: 1
                                border.color: Obd.obdConnected ? root.errColor : root.okColor
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.face
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: root.ink
                                    text: Obd.obdConnected ? "Desconectar" : "Conectar"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Obd.obdConnected ? Obd.disconnectAdapter() : Obd.connectAdapter()
                                }
                            }

                            Rectangle {
                                width: 110
                                height: 40
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: Obd.obdConnected ? root.accentSoft : "#18222e"
                                border.width: 1
                                border.color: Obd.obdConnected ? root.accent : root.glassBorder
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.face
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Obd.obdConnected ? root.accent : root.mutedInk
                                    text: "Leer fallas"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Obd.scanDtc()
                                }
                            }

                            Rectangle {
                                width: 100
                                height: 40
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#18222e"
                                border.width: 1
                                border.color: root.glassBorder
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.face
                                    font.pixelSize: 13
                                    color: Obd.obdConnected ? root.ink : root.mutedInk
                                    text: "Borrar"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Obd.clearDtc()
                                }
                            }
                        }
                    }

                    // Live engine gauges (when adapter connected) + DTC list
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
                                Rectangle {
                                    width: (parent.width - 12) / 2
                                    height: (parent.height - 12) / 2
                                    radius: 14
                                    color: root.glass
                                    border.width: 1
                                    border.color: root.glassBorder

                                    Column {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.margins: 14
                                        spacing: 6
                                        Text {
                                            font.family: root.face
                                            font.pixelSize: 12
                                            color: root.mutedInk
                                            text: modelData.label
                                        }
                                        Text {
                                            font.family: root.face
                                            font.pixelSize: 24
                                            font.bold: true
                                            color: root.ink
                                            text: modelData.val
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width * 0.48 - 12
                            height: parent.height
                            radius: 14
                            color: root.glass
                            border.width: 1
                            border.color: root.glassBorder

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8

                                Text {
                                    font.family: root.face
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: root.ink
                                    text: "Códigos de falla"
                                }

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
                                            anchors.left: parent.left
                                            anchors.leftMargin: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            font.family: root.face
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: root.errColor
                                            text: modelData
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
