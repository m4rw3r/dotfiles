import QtQuick
import QtTest
import "../features/notifications/policies/NotificationPresentationPolicy.js" as PresentationPolicy

TestCase {
  name: "NotificationPresentationPolicy"

  function entry(values) {
    return Object.assign({
      appName: "kitty",
      desktopEntry: "",
      appIcon: "kitty",
      summary: "Done",
      category: "",
      unread: true,
      urgency: 1
    }, values || {});
  }

  function notificationGroupCategory(key, label) {
    return `x-quickshell-group:${JSON.stringify({
      version: 1,
      key,
      label
    })}`;
  }

  function test_explicitGroupLabels() {
    const pi = entry({ category: notificationGroupCategory(`pi:${"a".repeat(64)}`, "Pi - kitty") });
    const oc = entry({ category: notificationGroupCategory(`oc:${"b".repeat(64)}`, "OC - quickshell") });

    compare(PresentationPolicy.sourceKey(pi), `notification-group:pi:${"a".repeat(64)}`);
    compare(PresentationPolicy.sourceKey(oc), `notification-group:oc:${"b".repeat(64)}`);

    const groups = PresentationPolicy.buildGroups([pi, oc], 2);
    compare(groups.length, 2);
    compare(groups[0].label, "Pi - kitty");
    compare(groups[1].label, "OC - quickshell");
    compare(PresentationPolicy.appLabel(pi), "kitty");
    compare(PresentationPolicy.appLabel(oc), "kitty");
  }

  function test_sameNameDifferentProjectIdsRemainSeparate() {
    const first = entry({ category: notificationGroupCategory(`pi:${"a".repeat(64)}`, "Pi - shared") });
    const second = entry({ category: notificationGroupCategory(`pi:${"b".repeat(64)}`, "Pi - shared") });

    verify(PresentationPolicy.sourceKey(first) !== PresentationPolicy.sourceKey(second));
    compare(PresentationPolicy.buildGroups([first, second], 2).length, 2);
  }

  function test_sameProjectGroupsAcrossNotifications() {
    const category = notificationGroupCategory(`oc:${"c".repeat(64)}`, "OC - kitty");
    const groups = PresentationPolicy.buildGroups([
      entry({ category, summary: "Done" }),
      entry({ category, summary: "Input required" })
    ], 2);

    compare(groups.length, 1);
    compare(groups[0].label, "OC - kitty");
    compare(groups[0].entryCount, 2);
  }

  function test_invalidAndOrdinaryCategoriesUseApplicationFallback() {
    const entries = [
      entry({ category: "im.received" }),
      entry({ category: "x-quickshell-group:not-json" }),
      entry({ category: "x-quickshell-group:{\"version\":1,\"key\":\"\",\"label\":\"Pi - kitty\"}" }),
      entry({ category: "x-quickshell-group:{\"version\":1,\"key\":\"pi:project\",\"label\":\"\"}" })
    ];

    for (let index = 0; index < entries.length; index += 1)
      compare(PresentationPolicy.sourceKey(entries[index]), "app:kitty");

    const groups = PresentationPolicy.buildGroups(entries, 2);
    compare(groups.length, 1);
    compare(groups[0].label, "kitty");
  }
}
