import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// One line of the volume mixer: title on top, [mute button | slider | percent] below.
// Used for output devices, applications and microphones.
ColumnLayout {
    id: row

    property var tray
    property string title: ""
    property string subtitle: ""
    property string glyph: ""              // monochrome glyph name (devices)
    property var themeIcon: ""             // application icon (theme icon name)
    property int volume: 0
    property bool muted: false
    property bool current: false           // this is the default output device
    property bool selectable: false        // clicking the title makes it the default device
    property string mutedGlyph: "volume-muted"
    property string normalGlyph: "volume-high"

    signal volumeSet(int value)
    signal muteToggled()
    signal selected()

    spacing: 0
    Layout.fillWidth: true

    // title line
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 1.7

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: PlasmaCore.Theme.highlightColor
            opacity: row.current ? 0.22 : (row.selectable && titleArea.containsMouse ? 0.12 : 0.0)
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: PlasmaCore.Units.smallSpacing
            anchors.rightMargin: PlasmaCore.Units.smallSpacing
            spacing: PlasmaCore.Units.smallSpacing

            PlasmaCore.IconItem {
                visible: row.themeIcon !== ""
                Layout.preferredWidth: PlasmaCore.Units.iconSizes.small
                Layout.preferredHeight: PlasmaCore.Units.iconSizes.small
                source: row.themeIcon
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.bold: row.current
                text: row.title
            }
            PlasmaComponents3.Label {
                visible: row.subtitle !== ""
                Layout.maximumWidth: PlasmaCore.Units.gridUnit * 6
                elide: Text.ElideRight
                opacity: 0.55
                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                text: row.subtitle
            }
            Glyph {
                visible: row.current
                Layout.preferredWidth: PlasmaCore.Units.iconSizes.small * 0.8
                Layout.preferredHeight: PlasmaCore.Units.iconSizes.small * 0.8
                name: "check"
            }
        }
        MouseArea {
            id: titleArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: row.selectable
            onClicked: row.selected()
        }
    }

    // control line
    RowLayout {
        Layout.fillWidth: true
        spacing: PlasmaCore.Units.smallSpacing

        Item {
            Layout.preferredWidth: PlasmaCore.Units.iconSizes.smallMedium
            Layout.preferredHeight: PlasmaCore.Units.iconSizes.smallMedium
            Glyph {
                anchors.fill: parent
                name: row.muted || row.volume === 0 ? row.mutedGlyph : row.normalGlyph
                opacity: row.muted ? 0.6 : 1.0
            }
            MouseArea {
                anchors.fill: parent
                onClicked: row.muteToggled()
            }
        }
        PlasmaComponents3.Slider {
            id: slider
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            onMoved: row.volumeSet(Math.round(value))
            onPressedChanged: row.tray.mixerDragging = pressed
        }
        // follow the real volume, except while the slider is being dragged
        Binding {
            target: slider
            property: "value"
            value: row.volume
            when: !slider.pressed
        }
        PlasmaComponents3.Label {
            Layout.preferredWidth: PlasmaCore.Units.gridUnit * 2.4
            horizontalAlignment: Text.AlignRight
            opacity: row.muted ? 0.55 : 1.0
            text: Math.round(slider.value) + "%"
        }
    }
}
