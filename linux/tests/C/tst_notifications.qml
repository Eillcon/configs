import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width: 380
    height: 200

    Desktop.NotificationPreview {
        id: preview
        duration: 80
    }

    Desktop.NotificationBanner {
        id: banner
        width: parent.width
        height: implicitHeight
        entry: preview.current
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2, padding: 10 })
        visible: !!entry
        onHideRequested: preview.clear()
    }

    TestCase {
        name: "NotificationPreview"
        when: windowShown
        readonly property var first: ({ title: "First", body: "<b>Plain text</b>" })
        readonly property var second: ({ title: "Second" })

        function init() {
            preview.clear();
            preview.quiet = false;
            preview.allowed = true;
        }

        function test_latest_banner_expires() {
            preview.offer(first);
            compare(preview.current, first);
            verify(banner.visible);
            preview.offer(second);
            compare(preview.current, second);
            tryCompare(preview, "current", null);
            verify(!banner.visible);
        }

        function test_dnd_and_fullscreen_do_not_queue_banners() {
            preview.offer(first);
            preview.quiet = true;
            compare(preview.current, null);
            preview.offer(second);
            preview.quiet = false;
            compare(preview.current, null);
            preview.offer(first);
            preview.allowed = false;
            compare(preview.current, null);
            preview.offer(second);
            preview.allowed = true;
            compare(preview.current, null);
            preview.offer(second);
            banner.hideRequested();
            compare(preview.current, null);
        }
    }
}
