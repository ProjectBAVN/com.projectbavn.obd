import QtQuick 2.4
import QtQuick.Window 2.0

Window {
    id: root
    title: "OBD-II Dashboard"
    visible: true
    width: 800
    height: 480
    flags: Qt.FramelessWindowHint
    color: "transparent"

    property int activeTab: 0

    Rectangle {
        anchors.fill: parent
        color: "#0b1017"

        // Top 48px reserved for firmware StatusBar
        Rectangle {
            id: statusBarSpacer
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 48
            color: "#080c12"
        }

        Item {
            anchors.top: statusBarSpacer.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // Sleek Header Bar (52px)
            Rectangle {
                id: topBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 52
                color: "#0f1621"

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: "#182230"
                }

                Column {
                    id: titleCol
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: "OBD-II Dashboard"
                        color: "#f1f5f9"
                        font.family: "Tahoma"
                        font.pixelSize: 17
                        font.bold: true
                    }

                    Row {
                        spacing: 6
                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: Obd.connected ? "#10b981" : (Obd.demoMode ? "#3b82f6" : "#f59e0b")
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Obd.statusText
                            color: "#7c93b0"
                            font.family: "Tahoma"
                            font.pixelSize: 11
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 88; height: 34; radius: 8
                        color: Obd.demoMode ? "#1d4ed8" : "#172231"
                        Text { anchors.centerIn: parent; text: Obd.demoMode ? "Demo: ON" : "Demo: OFF"; color: "#f8fafc"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Obd.toggleDemoMode() }
                    }

                    Rectangle {
                        width: 96; height: 34; radius: 8
                        color: Obd.connected ? "#2c1920" : "#16804a"
                        Text { anchors.centerIn: parent; text: Obd.connected ? "Disconnect" : "Connect"; color: Obd.connected ? "#f87171" : "#ffffff"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Obd.connected ? Obd.disconnectAdapter() : Obd.connectAdapter("")
                        }
                    }

                    Rectangle {
                        width: 86; height: 34; radius: 8
                        color: "#172231"
                        Text { anchors.centerIn: parent; text: "Launcher"; color: "#e2e8f0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Obd.returnToLauncher() }
                    }
                }
            }

            // Sub-tab Bar
            Rectangle {
                id: subBar
                anchors.top: topBar.bottom
                anchors.topMargin: 12
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                height: 38
                radius: 10
                color: "#111924"

                Row {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        model: ["Live Gauges", "DTC Codes"]
                        delegate: Rectangle {
                            width: (subBar.width - 10) / 2
                            height: subBar.height - 6
                            radius: 8
                            color: root.activeTab === index ? "#1f334d" : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: root.activeTab === index ? "#f8fafc" : "#94a3b8"
                                font.family: "Tahoma"
                                font.pixelSize: 12
                                font.bold: root.activeTab === index
                            }
                            MouseArea { anchors.fill: parent; onClicked: root.activeTab = index }
                        }
                    }
                }
            }

            // TAB 0: LIVE GAUGES
            Column {
                visible: root.activeTab === 0
                anchors.top: subBar.bottom
                anchors.topMargin: 12
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 10

                    // RPM Card
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 168
                        radius: 12
                        color: "#131c28"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10

                            Text { text: "ENGINE RPM"; color: "#7c93b0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                            Text {
                                text: Obd.rpm
                                color: Obd.rpm > 4500 ? "#f87171" : "#34d399"
                                font.family: "Tahoma"
                                font.pixelSize: 48
                                font.bold: true
                            }

                            Rectangle {
                                width: parent.width
                                height: 10
                                radius: 5
                                color: "#1e293b"
                                Rectangle {
                                    width: Math.min(parent.width, parent.width * (Obd.rpm / 7000.0))
                                    height: parent.height
                                    radius: 5
                                    color: Obd.rpm > 4500 ? "#ef4444" : "#10b981"
                                }
                            }
                        }
                    }

                    // Speed Card
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 168
                        radius: 12
                        color: "#131c28"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10

                            Text { text: "VEHICLE SPEED"; color: "#7c93b0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                            Row {
                                spacing: 8
                                Text {
                                    text: Obd.speedKmh
                                    color: "#f8fafc"
                                    font.family: "Tahoma"
                                    font.pixelSize: 48
                                    font.bold: true
                                }
                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 10
                                    text: "km/h"
                                    color: "#94a3b8"
                                    font.family: "Tahoma"
                                    font.pixelSize: 16
                                }
                            }
                            Text {
                                text: "Device: " + Obd.devicePath
                                color: "#64748b"
                                font.family: "Tahoma"
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 20) / 3
                        height: 126
                        radius: 12
                        color: "#131c28"
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "COOLANT"; color: "#7c93b0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Obd.coolantC + " \u00B0C"; color: Obd.coolantC > 102 ? "#f87171" : "#60a5fa"; font.family: "Tahoma"; font.pixelSize: 30; font.bold: true }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 20) / 3
                        height: 126
                        radius: 12
                        color: "#131c28"
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "BATTERY"; color: "#7c93b0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Obd.voltage.toFixed(1) + " V"; color: "#5eead4"; font.family: "Tahoma"; font.pixelSize: 30; font.bold: true }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 20) / 3
                        height: 126
                        radius: 12
                        color: "#131c28"
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "ENGINE LOAD"; color: "#7c93b0"; font.family: "Tahoma"; font.pixelSize: 12; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Obd.engineLoad + " %"; color: "#fbbf24"; font.family: "Tahoma"; font.pixelSize: 30; font.bold: true }
                        }
                    }
                }
            }

            // TAB 1: DTC CODES
            Item {
                visible: root.activeTab === 1
                anchors.top: subBar.bottom
                anchors.topMargin: 12
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14

                Row {
                    id: dtcActions
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 42
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) / 2; height: 42; radius: 10; color: "#1c2d4a"
                        Text { anchors.centerIn: parent; text: "Scan Fault Codes (Mode 03)"; color: "#dbeafe"; font.family: "Tahoma"; font.pixelSize: 13; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Obd.scanDtc() }
                    }
                    Rectangle {
                        width: (parent.width - 10) / 2; height: 42; radius: 10; color: "#2c1920"
                        Text { anchors.centerIn: parent; text: "Clear Fault Codes (Mode 04)"; color: "#fca5a5"; font.family: "Tahoma"; font.pixelSize: 13; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Obd.clearDtc() }
                    }
                }

                Text {
                    visible: Obd.dtcList.length === 0
                    anchors.centerIn: parent
                    text: "No fault codes stored (tap Scan Fault Codes)"
                    color: "#64748b"
                    font.family: "Tahoma"
                    font.pixelSize: 14
                }

                ListView {
                    anchors.top: dtcActions.bottom
                    anchors.topMargin: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: 8
                    clip: true
                    model: Obd.dtcList

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 50
                        radius: 10
                        color: "#131c28"
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 14; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: modelData
                            color: "#fca5a5"
                            font.family: "Tahoma"
                            font.pixelSize: 14
                            font.bold: true
                        }
                    }
                }
            }
        }
    }
}
