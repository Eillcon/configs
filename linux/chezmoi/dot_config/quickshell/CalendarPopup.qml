import QtQuick
import QtQuick.Layouts

FocusScope {
    id: calendar
    required property var theme
    required property date today
    property date selectedDate: localDate(today.getFullYear(), today.getMonth(), today.getDate())
    readonly property int selectedYear: selectedDate.getFullYear()
    readonly property int selectedMonth: selectedDate.getMonth()
    readonly property date month: localDate(selectedYear, selectedMonth, 1)
    readonly property var days: {
        const offset = (month.getDay() + 6) % 7;
        return Array.from({ length: 42 }, (_, index) =>
            localDate(month.getFullYear(), month.getMonth(), 1 - offset + index));
    }

    function localDate(year, month, day) {
        // Use local noon so date arithmetic stays on the intended civil day at DST changes.
        return new Date(year, month, day, 12);
    }

    function sameDay(left, right) {
        return left.getFullYear() === right.getFullYear()
            && left.getMonth() === right.getMonth()
            && left.getDate() === right.getDate();
    }

    function moveDays(count) {
        selectedDate = localDate(selectedDate.getFullYear(), selectedDate.getMonth(), selectedDate.getDate() + count);
    }

    function moveMonths(count) {
        const next = selectedDate.getMonth() + count;
        const lastDay = localDate(selectedDate.getFullYear(), next + 1, 0).getDate();
        selectedDate = localDate(selectedDate.getFullYear(), next, Math.min(selectedDate.getDate(), lastDay));
    }

    function selectDate(date) {
        selectedDate = date;
        forceActiveFocus();
    }

    function goToday() {
        selectDate(localDate(today.getFullYear(), today.getMonth(), today.getDate()));
    }

    Keys.onLeftPressed: moveDays(-1)
    Keys.onRightPressed: moveDays(1)
    Keys.onUpPressed: moveDays(-7)
    Keys.onDownPressed: moveDays(7)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            goToday();
            event.accepted = true;
            return;
        }
        if (event.key !== Qt.Key_PageUp && event.key !== Qt.Key_PageDown) return;
        moveMonths(event.key === Qt.Key_PageUp ? -1 : 1);
        event.accepted = true;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            BarButton {
                theme: calendar.theme
                label: "‹"
                Accessible.name: qsTr("Previous month")
                onClicked: calendar.moveMonths(-1)
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: Qt.formatDate(calendar.month, "MMMM yyyy")
                color: calendar.theme.accent
                font.family: calendar.theme.font
                font.pointSize: calendar.theme.size + 1
            }
            BarButton {
                theme: calendar.theme
                label: "›"
                Accessible.name: qsTr("Next month")
                onClicked: calendar.moveMonths(1)
            }
        }

        GridLayout {
            objectName: "calendarGrid"
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            columnSpacing: 2
            rowSpacing: 2
            uniformCellWidths: true
            uniformCellHeights: true
            Repeater {
                model: 7
                Text {
                    required property int index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: Qt.formatDate(calendar.days[index], "ddd")
                    color: calendar.theme.muted
                    font.family: calendar.theme.font
                    font.pointSize: calendar.theme.size
                    elide: Text.ElideRight
                }
            }
            Repeater {
                model: calendar.days
                delegate: BarButton {
                    required property date modelData
                    required property int index
                    objectName: "calendarDay" + index
                    readonly property bool isToday: calendar.sameDay(modelData, calendar.today)
                    readonly property bool thisMonth: modelData.getMonth() === calendar.month.getMonth()
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    theme: calendar.theme
                    pill: true
                    selected: calendar.sameDay(modelData, calendar.selectedDate)
                    occupied: isToday
                    activeFocusOnTab: false
                    opacity: thisMonth || selected ? 1 : 0.55
                    label: String(modelData.getDate())
                    Accessible.name: Qt.formatDate(modelData, "dddd d MMMM yyyy")
                    Accessible.description: isToday ? qsTr("Today") : ""
                    onClicked: calendar.selectDate(modelData)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Qt.formatDate(calendar.selectedDate, "ddd d MMM yyyy")
                color: calendar.theme.muted
                font.family: calendar.theme.font
                font.pointSize: calendar.theme.size
            }
            BarButton { theme: calendar.theme; label: qsTr("Today"); onClicked: calendar.goToday() }
        }
    }
}
