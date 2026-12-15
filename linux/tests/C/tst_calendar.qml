import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width: 320
    height: 320
    Desktop.CalendarPopup {
        id: calendar
        anchors.fill: parent
        today: new Date(2024, 0, 31, 12)
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2 })
    }
    TestCase {
        name: "Calendar"
        when: windowShown
        function checkDate(date, year, month, day) {
            compare(date.getFullYear(), year);
            compare(date.getMonth(), month - 1);
            compare(date.getDate(), day);
        }
        function init() {
            calendar.goToday();
            tryCompare(calendar, "activeFocus", true);
        }
        function test_grid() {
            compare(calendar.days.length, 42);
            checkDate(calendar.days[0], 2024, 1, 1);
            checkDate(calendar.days[6], 2024, 1, 7);
            keyClick(Qt.Key_PageDown);
            checkDate(calendar.days[0], 2024, 1, 29);
            checkDate(calendar.days[34], 2024, 3, 3);
        }
        function test_mouse_selection() {
            verify(waitForPolish(findChild(calendar, "calendarGrid")));
            const day = findChild(calendar, "calendarDay9");
            verify(day !== null);
            verify(waitForRendering(day));
            mouseClick(day);
            checkDate(calendar.selectedDate, 2024, 1, 10);
            verify(calendar.activeFocus);
        }
        function test_keyboard_across_boundaries() {
            checkDate(calendar.selectedDate, 2024, 1, 31);
            keyClick(Qt.Key_PageDown);
            checkDate(calendar.selectedDate, 2024, 2, 29);
            keyClick(Qt.Key_Right);
            checkDate(calendar.selectedDate, 2024, 3, 1);
            keyClick(Qt.Key_Up);
            checkDate(calendar.selectedDate, 2024, 2, 23);
            keyClick(Qt.Key_Down);
            checkDate(calendar.selectedDate, 2024, 3, 1);
            keyClick(Qt.Key_Left);
            checkDate(calendar.selectedDate, 2024, 2, 29);
            keyClick(Qt.Key_PageUp);
            checkDate(calendar.selectedDate, 2024, 1, 29);
            keyClick(Qt.Key_Home);
            checkDate(calendar.selectedDate, 2024, 1, 31);
        }
    }
}
