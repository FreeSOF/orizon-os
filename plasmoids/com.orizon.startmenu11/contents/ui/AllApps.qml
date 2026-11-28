import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// "All applications" as in the big Windows 11 menu: letters (or categories), each with its apps as a grid or a list;
// the view button on the top right switches Grid / List / Categories.
Column {
    id: all
    property var host          // the Core of the menu (named `host`: a property called `core` would hide the id `core`)
    property real cellW: 90
    property real unit: 18
    property string title: host.t("Все", "All")
    property bool withBack: false      // a "Back" button in the header (the compact menu shows this as a page)
    signal menuRequested(var app, var scenePos)
    signal backRequested()
    signal viewMenuRequested(var anchorItem)      // the "View" menu: the start menu shows it (CtxMenu)

    RowLayout {
        width: parent.width
        height: all.unit * 3
        PlasmaComponents3.Label { Layout.fillWidth: true; font.bold: true; text: all.title }
        PlasmaComponents3.Button {
            id: viewBtn
            flat: true
            text: host.t("Вид: ", "View: ") + [host.t("Сетка", "Grid"), host.t("Список", "List"), host.t("Категории", "Categories")][host.cfg.allView]
            icon.name: "arrow-down"
            onClicked: all.viewMenuRequested(viewBtn)
        }
        PlasmaComponents3.Button {
            visible: all.withBack
            flat: true
            text: host.t("‹  Назад", "‹  Back")
            onClicked: all.backRequested()
        }
    }
    Repeater {
        model: host.grouped(host.cfg.allView === 2 ? 1 : 0)
        Column {
            width: all.width
            PlasmaComponents3.Label {
                height: all.unit * 2.3
                verticalAlignment: Text.AlignVCenter
                opacity: 0.75
                font.bold: true
                text: modelData.title
            }
            Flow {
                visible: host.cfg.allView !== 1
                width: parent.width
                Repeater {
                    model: host.cfg.allView !== 1 ? modelData.apps : []
                    AppCell {
                        app: modelData
                        size: all.cellW
                        onLaunched: host.launchApp(modelData.id)
                        onMenuRequested: all.menuRequested(modelData, scenePos)
                    }
                }
            }
            Column {
                visible: host.cfg.allView === 1
                width: parent.width
                Repeater {
                    model: host.cfg.allView === 1 ? modelData.apps : []
                    Item {
                        width: all.width
                        height: all.unit * 2.5
                        Rectangle { anchors.fill: parent; radius: 6; color: PlasmaCore.Theme.textColor; opacity: lm.containsMouse ? 0.1 : 0 }
                        CrispIcon {
                            id: lIcon
                            width: PlasmaCore.Units.iconSizes.smallMedium; height: width
                            anchors.left: parent.left; anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            source: modelData.icon
                        }
                        PlasmaComponents3.Label {
                            anchors.left: lIcon.right; anchors.leftMargin: 12
                            anchors.right: parent.right; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: modelData.name
                        }
                        MouseArea {
                            id: lm
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: {
                                if (mouse.button === Qt.RightButton) all.menuRequested(modelData, mapToItem(null, mouse.x, mouse.y))
                                else host.launchApp(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
