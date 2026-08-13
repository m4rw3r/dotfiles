import QtQuick
import QtTest
import "../features/notifications/policies/NotificationPolicy.js" as NotificationPolicy

TestCase {
    name: "NotificationPolicy"

    function test_deadlines_data() {
        return [
            { tag: "positive-clamps-toast-only", timeout: 30000, critical: false, transient: false, toast: 22000, notification: 40000 },
            { tag: "short-positive-honors-protocol", timeout: 1000, critical: false, transient: false, toast: 13500, notification: 11000 },
            { tag: "critical-positive-keeps-toast-sticky", timeout: 5000, critical: true, transient: false, toast: 0, notification: 15000 },
            { tag: "zero-persistent-hides-toast", timeout: 0, critical: false, transient: false, toast: 16500, notification: 0 },
            { tag: "zero-transient-is-sticky", timeout: 0, critical: false, transient: true, toast: 0, notification: 0 },
            { tag: "zero-critical-is-sticky", timeout: 0, critical: true, transient: false, toast: 0, notification: 0 },
            { tag: "default-normal", timeout: -1, critical: false, transient: false, toast: 16500, notification: 0 },
            { tag: "default-transient-expires", timeout: -1, critical: false, transient: true, toast: 16500, notification: 16500 },
            { tag: "default-critical-is-sticky", timeout: -1, critical: true, transient: false, toast: 0, notification: 0 }
        ];
    }

    function test_deadlines(data) {
        const result = NotificationPolicy.deadlines(10000, data.timeout, data.critical, data.transient, 6500, 3500, 12000);
        compare(result.toastExpiresAt, data.toast);
        compare(result.notificationExpiresAt, data.notification);
    }

    function test_boundedText() {
        compare(NotificationPolicy.boundedText("  Hello <b>world</b>  ", 32), "Hello world");
        compare(NotificationPolicy.boundedText("123456", 4), "1234");
    }

    function test_safeImageSource() {
        compare(NotificationPolicy.safeImageSource("image://qsimage/1", 64), "image://qsimage/1");
        compare(NotificationPolicy.safeImageSource("image://icon/utilities-terminal", 64), "");
        compare(NotificationPolicy.safeImageSource("file:///tmp/example.png", 64), "file:///tmp/example.png");
        compare(NotificationPolicy.safeImageSource("https://example.com/image.png", 64), "");
        compare(NotificationPolicy.safeImageSource("data:image/png;base64,AAAA", 64), "");
        compare(NotificationPolicy.safeImageSource(`file:///${"x".repeat(64)}`, 64), "");
    }

    function test_actionDescriptors() {
        compare(NotificationPolicy.actionDescriptors([
            { identifier: "secondary", text: "  Secondary  " },
            { identifier: "default", text: "<b>Open item</b>" },
            { identifier: "ignored", text: "Ignored" }
        ], 2, 20), [
            { index: 0, primary: false, text: "Secondary" },
            { index: 1, primary: true, text: "Open item" }
        ]);
    }

    function test_primaryActionFallback() {
        const actions = [{ identifier: "first", text: "" }, { identifier: "second", text: "Other" }];
        compare(NotificationPolicy.primaryActionIndex(actions), 0);
        compare(NotificationPolicy.primaryActionText(actions, 20), "Open");
        compare(NotificationPolicy.primaryActionIndex([]), -1);
        compare(NotificationPolicy.primaryActionText([], 20), "");
    }

    function test_actionInvocationRetention() {
        verify(NotificationPolicy.actionInvocationShouldForget({ resident: false }, true));
        verify(NotificationPolicy.actionInvocationShouldForget({}, true));
        verify(!NotificationPolicy.actionInvocationShouldForget({ resident: true }, true));
        verify(!NotificationPolicy.actionInvocationShouldForget({ resident: false }, false));
        verify(!NotificationPolicy.actionInvocationShouldForget(null, true));
    }
}
