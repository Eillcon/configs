import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop
import "../../chezmoi/dot_config/quickshell/Calculator.js" as Calculator
import "../../chezmoi/dot_config/quickshell/Shortcuts.js" as Shortcuts

Item {
    width: 480
    height: 400

    Desktop.Launcher {
        id: launcher
        anchors.fill: parent
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2 })
        applications: [
            { label: "Foot", name: "foot", words: "foot terminal" },
            { label: "Files", name: "files", words: "files browser" }
        ]
        workspaces: [
            { workspace: 5, label: "Workspace 5", name: "workspace 5", words: "workspace 5", detail: "Empty" }
        ]
        shortcuts: Shortcuts.readBindings("bind=Ctrl,5,view,5,0\nbindr=SUPER,Super_L,spawn,quickshell ipc call desktop launcher\nbindr=SUPER,Super_R,spawn,quickshell ipc call desktop launcher\nbind=Alt,Return,spawn,foot\nbind=Ctrl,x,spawn,private command")
        actions: [
            { action: "controls", label: "System controls", name: "system controls", words: "system controls audio" }
        ]
    }

    SignalSpy { id: requested; target: launcher; signalName: "searchRequested" }
    SignalSpy { id: chosen; target: launcher; signalName: "chosen" }
    SignalSpy { id: power; target: launcher; signalName: "powerRequested" }
    SignalSpy { id: dismissed; target: launcher; signalName: "dismissed" }

    TestCase {
        name: "Launcher"
        when: windowShown
        readonly property var search: findChild(launcher, "launcherSearch")

        function init() {
            launcher.focusSearch();
            tryCompare(search, "activeFocus", true);
            keyClick(Qt.Key_A, Qt.ControlModifier);
            keyClick(Qt.Key_Backspace);
            requested.clear();
            chosen.clear();
            power.clear();
            dismissed.clear();
        }

        function test_search_and_activate() {
            compare(launcher.results.length, 2);
            for (const key of "action: audio") keyClick(key);
            compare(launcher.results.length, 1);
            compare(launcher.results[0].action, "controls");
            compare(chosen.count, 0);
            keyClick(Qt.Key_Return);
            compare(chosen.count, 1);
            compare(chosen.signalArguments[0][0].action, "controls");
            keyClick(Qt.Key_A, Qt.ControlModifier);
            for (const key of "app: audio") keyClick(key);
            compare(launcher.results.length, 0);
            keyClick(Qt.Key_Return);
            compare(chosen.count, 1);
        }

        function enterQuery(query) {
            keyClick(Qt.Key_A, Qt.ControlModifier);
            keyClick(Qt.Key_Backspace);
            for (const key of query) keyClick(key);
        }

        function test_workspace_and_shortcut_search() {
            enterQuery("workspace: 5");
            compare(launcher.results.length, 1);
            keyClick(Qt.Key_Return);
            compare(chosen.signalArguments[0][0].workspace, 5);
            enterQuery("shortcut: super");
            compare(launcher.results.length, 1);
            compare(launcher.results[0].detail, "Tap Super");
            keyClick(Qt.Key_Return);
            compare(chosen.signalArguments[1][0].copy, "Tap Super");
            enterQuery("shortcut: private");
            compare(launcher.results.length, 0);
        }

        function test_demo_prefixes() {
            enterQuery("> audio");
            compare(launcher.results.length,1);
            compare(launcher.results[0].action,"controls");
            enterQuery("? 5");
            compare(launcher.results[0].workspace,5);
            enterQuery(". omega");
            tryCompare(requested,"count",1);
            compare(requested.signalArguments[0][0],"symbol");
        }

        function test_modifier_groups() {
            const input = "var=system_leader,SUPER+CTRL\nbind="+ "$"+"{system_leader},d,spawn,quickshell ipc call desktop display";
            compare(Shortcuts.readBindings(input)[0].detail,"Super+Ctrl+D");
            compare(Shortcuts.readBindings(input.replace("SUPER+CTRL","ALT"))[0].detail,"Alt+D");
        }

        function test_direct_desktop_shortcut_reference() {
            const direct = Shortcuts.readBindings("bind=SUPER+CTRL,d,spawn,quickshell ipc call desktop display\nbind=SUPER+CTRL,c,spawn,quickshell ipc call desktop tool clipboard\nbind=SUPER+SHIFT,Tab,toggleoverview");
            compare(direct.length, 3);
            compare(direct[0].label, "Display settings");
            compare(direct[0].detail, "Super+Ctrl+D");
            compare(direct[1].label, "Clipboard history");
            compare(direct[1].detail, "Super+Ctrl+C");
            compare(direct[2].label, "Window overview");
        }

        function test_approved_shortcut_names() {
            const rows=Shortcuts.readBindings("bind=ALT,2,tag,2,0\nbind=ALT+SHIFT,2,tagsilent,2,0\nbind=SUPER+SHIFT,Tab,spawn,quickshell ipc call desktop layouts\nbind=SUPER,slash,spawn,quickshell ipc call desktop shortcuts");
            compare(rows[0].label,"Move window to workspace and follow 2")
            compare(rows[1].label,"Move window to workspace and stay 2")
            compare(rows[2].label,"Select workspace layout")
            compare(rows[3].label,"Shortcut reference")
        }
        function test_external_search() {
            enterQuery("symbol: omega");
            compare(chosen.count, 0);
            tryCompare(requested, "count", 1);
            compare(requested.signalArguments[0][0], "symbol");
            compare(requested.signalArguments[0][1], "omega");
            const request = requested.signalArguments[0][2];
            launcher.acceptSearchResults("symbol: stale", [{label:"stale",copy:"bad"}]);
            compare(launcher.results.length, 0);
            launcher.acceptSearchResults(request, [{label:"Omega",copy:"Ω"}]);
            compare(launcher.results.length, 1);
            keyClick(Qt.Key_Return);
            compare(chosen.count, 1);
            compare(chosen.signalArguments[0][0].copy, "Ω");
            enterQuery("app: foot");
            launcher.acceptSearchResults(request, [{label:"stale",copy:"bad"}]);
            compare(launcher.results.length, 1);
            compare(launcher.results[0].name, "foot");
        }

        function test_calculator() {
            enterQuery("= (12 + 4) / 2");
            compare(launcher.results.length, 1);
            compare(launcher.results[0].label, "8");
            compare(chosen.count, 0);
            keyClick(Qt.Key_Return);
            compare(chosen.signalArguments[0][0].copy, "8");
            enterQuery("calc: 3/0");
            compare(launcher.results.length, 0);
            compare(Calculator.calculate("1e3 / -2 + .5"), "-499.5");
            compare(Calculator.calculate("0.1 + 0.2"), "0.3");
            compare(Calculator.calculate("7 % 3"), "1");
            for (const invalid of ["1 +", "1/0", "1e309", "alert(1)", "2 2", "(2", "2**3", "2".repeat(121)])
                compare(Calculator.calculate(invalid), null);
        }

        function test_selection_and_escape() {
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            compare(chosen.signalArguments[0][0].label, "Files");
            keyClick(Qt.Key_Escape);
            compare(dismissed.count, 1);
        }

        function test_power_focus_and_confirmation() {
            keyClick(Qt.Key_Tab);
            verify(!search.activeFocus);
            keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
            verify(search.activeFocus);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Return);
            compare(power.count, 0);
            keyClick(Qt.Key_Escape);
            compare(dismissed.count, 0);
            compare(power.count, 0);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Return);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Return);
            compare(power.count, 1);
            compare(power.signalArguments[0][0], "sleep");
        }

        function test_power_arrows() {
            const window = launcher.Window.window;
            keyClick(Qt.Key_Tab);
            compare(window.activeFocusItem.label, "Lock");
            for (const label of ["Sleep", "Log out", "Restart", "Shut down", "Lock"]) {
                keyClick(Qt.Key_Right);
                compare(window.activeFocusItem.label, label);
            }
            for (const label of ["Shut down", "Restart", "Log out", "Sleep", "Lock", "Shut down"]) {
                keyClick(Qt.Key_Left);
                compare(window.activeFocusItem.label, label);
            }
            keyClick(Qt.Key_Return);
            compare(window.activeFocusItem.label, "Cancel");
            compare(power.count, 0);
            keyClick(Qt.Key_Right);
            compare(window.activeFocusItem.label, "Confirm");
            keyClick(Qt.Key_Left);
            compare(window.activeFocusItem.label, "Cancel");
            keyClick(Qt.Key_Escape);
            compare(window.activeFocusItem.label, "Lock");
            compare(power.count, 0);
        }
    }
}
