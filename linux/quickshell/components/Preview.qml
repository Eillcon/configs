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
                                id: shortcutRow
                                required property string modelData
                                visible: text.toLowerCase().includes(filter.text.toLowerCase())
                                shortcutText: Commands.keys(modelData).join(", ")
                                detailText: Commands.argv(modelData).join(" ")
                                text: shortcutText + " " + detailText
                                onClicked: details.open()
                                Popup {
                                    id: details
                                    parent: shortcutRow
                                    width: Math.min(shortcutRow.width, detailLabel.implicitWidth + leftPadding + rightPadding)
                                    x: Math.max(0, shortcutRow.width - width)
                                    y: shortcutRow.height + Style.gap
                                    contentItem: DesktopText {
                                        id: detailLabel
                                        horizontalAlignment: Text.AlignRight
                                        text: Settings.roles[shortcutRow.modelData]
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Q.Column {
                visible: tabs.currentIndex === 1
                width: body.width
                spacing: Style.gap
                NotchShape { width: parent.width; Icon { anchors.centerIn: parent; text: Icons.play } }
                Row {
                    width: parent.width
                    spacing: Math.min(Style.padding, width / 4)
                    Card {
                        id: artwork
                        width: Math.min(160, (parent.width - parent.spacing) * 0.4)
                        clip: true
                        CoverArt { anchors.fill: parent; source: root.wallpaper }
                    }
                    Card {
                        width: Math.max(0, parent.width - artwork.width - parent.spacing)
                        height: artwork.height
                        clip: true
                        Q.Column {
                            anchors.fill: parent
                            anchors.margins: Math.min(Style.gap, parent.width / 8, parent.height / 8)
                            spacing: Math.min(Style.gap, height / 4)
                            Graph {
                                width: parent.width
                                height: (parent.height - parent.spacing) * 0.55
                                samples: [0.2, 0.45, 0.32, 0.78, 0.55, 0.3].map(v => v * level.value)
                            }
                            Spectrum {
                                width: parent.width
                                height: (parent.height - parent.spacing) * 0.45
                                levels: [0.3, 0.6, 0.85, 0.7, 0.4, 0.55, 0.35].map(v => v * level.value)
                            }
                        }
                    }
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
