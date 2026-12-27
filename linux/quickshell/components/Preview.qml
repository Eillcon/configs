import QtQuick
import QtQuick as Q
import "../core"

Surface {
    id: root
    signal dismissed()
    implicitWidth: 440
    implicitHeight: body.implicitHeight + 2 * Style.padding
    Flickable {
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: root.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Q.Column {
            id: body
            x: Style.padding
            y: Style.padding
            width: Math.max(1, root.width - 2 * x)
            spacing: Style.padding
            SettingRow {
                width: parent.width
                label: Settings.appearance.name + "  /  " + Settings.profile
                IconButton { text: Icons.close; Accessible.name: "Close"; onClicked: root.dismissed() }
            }
            Divider { width: parent.width }
            Tabs { id: tabs; labels: ["Controls", "Visuals"] }
            SettingGroup {
                visible: tabs.currentIndex === 0
                title: "Application shortcuts"
                width: parent.width
                Input { id: filter; width: parent.width; placeholderText: "Filter applications" }
                ScrollArea {
                    width: parent.width
                    height: Style.control * 3 + Style.gap * 2
                    Q.Column {
                        width: parent.width
                        spacing: Style.gap
                        Q.Repeater {
                            model: ["terminal", "file_manager", "browser"]
                            ListRow {
                                required property string modelData
                                visible: text.toLowerCase().includes(filter.text.toLowerCase())
                                text: Commands.keys(modelData).join(", ") + "    " + Commands.argv(modelData).join(" ")
                                onClicked: details.open()
                                Popup {
                                    id: details
                                    DesktopText { text: Settings.roles[modelData] }
                                }
                            }
                        }
                    }
                }
            }
            Q.Column {
                visible: tabs.currentIndex === 1
                spacing: Style.gap
                NotchShape { width: body.width; Icon { anchors.centerIn: parent; text: Icons.play } }
                Flow {
                    width: body.width
                    spacing: Style.padding
                    Card {
                        width: 160
                        CoverArt { anchors.fill: parent; source: root.wallpaper }
                    }
                    Graph { samples: [0.2, 0.3, level.value, 0.4, 0.7, 0.3] }
                    Spectrum { levels: [0.3, 0.6, level.value, 0.8, 0.4] }
                }
            }
            Toggle { id: enabledSwitch; text: "Enable slider"; checked: true }
            Flow {
                width: body.width
                spacing: Style.padding
                Slider { id: level; enabled: enabledSwitch.checked; value: 0.6; width: Math.min(240, body.width) }
                Ring { value: level.value }
                Pill {
                    width: 80
                    height: Style.control
                    DesktopText { anchors.centerIn: parent; text: Math.round(level.value * 100) + "%" }
                }
            }
            Progress { width: parent.width; value: level.value }
        }
    }
    property url wallpaper
}
