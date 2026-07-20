pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "policies/LauncherSearchPolicy.js" as LauncherSearchPolicy

Item {
  id: root

  property string query: ""
  property int limit: 240
  property var results: []
  property var hiddenEntries: ["id:amdgpu_top.desktop", "id:amdgpu_top-tui.desktop", "id:bssh.desktop", "id:bvnc.desktop", "id:btop.desktop", "id:calf.desktop", "id:dropbox.desktop", "id:htop.desktop", "id:nm-connection-editor.desktop", "id:org.gnome.Extensions.desktop", "id:org.gnome.Shell.Extensions.desktop", "id:assistant.desktop", "id:linguist.desktop", "id:qdbusviewer.desktop", "id:qt6ct.desktop", "id:qv4l2.desktop", "id:qvidcap.desktop", "id:org.gnome.Settings.desktop", "id:wpa_gui.desktop", "id:zellij.desktop"]
  property var boostedEntries: []
  property int boostedEntryScore: 180
  property int maxUsageRecords: 160
  property bool refreshScheduled: false
  property bool entryCacheDirty: true
  property bool hiddenLookupDirty: true
  property bool boostedLookupDirty: true
  property var cachedEntryRecords: []

  property var hiddenLookup: ({})
  property var boostedLookup: ({})
  property var hiddenEntriesSnapshot: []
  property var boostedEntriesSnapshot: []

  PersistentProperties {
    id: persistedUsage

    reloadableId: "launcher-usage-state"

    property string usageJson: "{}"
  }

  function scheduleRefresh() {
    if (refreshScheduled)
      return;

    refreshScheduled = true;
    Qt.callLater(root.flushScheduledRefresh);
  }

  function flushScheduledRefresh() {
    if (!refreshScheduled)
      return;

    refreshScheduled = false;
    refreshNow();
  }

  function invalidateEntryCache() {
    entryCacheDirty = true;
    scheduleRefresh();
  }

  function rebuildEntryCache() {
    const entries = DesktopEntries.applications.values;
    const records = [];
    const seenEntryKeys = {};

    for (let index = 0; index < entries.length; index += 1) {
      const entry = entries[index];
      if (!entry)
        continue;

      const record = LauncherSearchPolicy.buildEntryRecord(entry, index);
      if (seenEntryKeys[record.key])
        continue;
      seenEntryKeys[record.key] = true;
      records.push(record);
    }

    cachedEntryRecords = records;
    entryCacheDirty = false;
  }

  function rebuildHiddenLookup() {
    hiddenLookup = LauncherSearchPolicy.buildCurationLookup(hiddenEntries);
    hiddenEntriesSnapshot = LauncherSearchPolicy.snapshotCurationList(hiddenEntries);
    hiddenLookupDirty = false;
  }

  function rebuildBoostedLookup() {
    boostedLookup = LauncherSearchPolicy.buildCurationLookup(boostedEntries);
    boostedEntriesSnapshot = LauncherSearchPolicy.snapshotCurationList(boostedEntries);
    boostedLookupDirty = false;
  }

  function entryKey(entry) {
    for (let index = 0; index < cachedEntryRecords.length; index += 1) {
      const record = cachedEntryRecords[index];
      if (record.entry === entry)
        return record.key;
    }
    return LauncherSearchPolicy.buildEntryRecord(entry, -1).key;
  }

  function nonNegativeInteger(value) {
    const number = Number(value);
    if (!isFinite(number) || number < 0)
      return 0;
    return Math.floor(number);
  }

  function cleanUsageRecord(record) {
    if (!record || typeof record !== "object" || Array.isArray(record))
      return null;

    const launchCount = nonNegativeInteger(record.launchCount);
    const lastLaunchedAt = nonNegativeInteger(record.lastLaunchedAt);
    const lastLaunchSerial = nonNegativeInteger(record.lastLaunchSerial);
    if (launchCount === 0 && lastLaunchedAt === 0 && lastLaunchSerial === 0)
      return null;

    return {
      launchCount,
      lastLaunchedAt,
      lastLaunchSerial
    };
  }

  function cleanUsageState(state) {
    const clean = {
      nextSerial: 1,
      entries: {}
    };
    if (!state || typeof state !== "object" || Array.isArray(state))
      return clean;

    clean.nextSerial = Math.max(1, nonNegativeInteger(state.nextSerial));

    const entries = state.entries;
    if (!entries || typeof entries !== "object" || Array.isArray(entries))
      return clean;

    const keys = Object.keys(entries);
    for (let i = 0; i < keys.length; i += 1) {
      const key = String(keys[i] || "");
      const record = cleanUsageRecord(entries[key]);
      if (key !== "" && record)
        clean.entries[key] = record;
    }
    return clean;
  }

  function usageState() {
    try {
      return cleanUsageState(JSON.parse(persistedUsage.usageJson || "{}"));
    } catch (error) {
      return {
        nextSerial: 1,
        entries: {}
      };
    }
  }

  function saveUsageState(state) {
    const clean = cleanUsageState(state);
    const keys = Object.keys(clean.entries);
    keys.sort((a, b) => {
      const recordA = clean.entries[a];
      const recordB = clean.entries[b];
      if (recordB.lastLaunchSerial !== recordA.lastLaunchSerial)
        return recordB.lastLaunchSerial - recordA.lastLaunchSerial;
      if (recordB.lastLaunchedAt !== recordA.lastLaunchedAt)
        return recordB.lastLaunchedAt - recordA.lastLaunchedAt;
      if (recordB.launchCount !== recordA.launchCount)
        return recordB.launchCount - recordA.launchCount;
      return a.localeCompare(b);
    });

    const prunedEntries = {};
    const recordLimit = Math.min(keys.length, Math.max(0, maxUsageRecords));
    for (let i = 0; i < recordLimit; i += 1) {
      const key = keys[i];
      prunedEntries[key] = clean.entries[key];
    }

    persistedUsage.usageJson = JSON.stringify({
      nextSerial: clean.nextSerial,
      entries: prunedEntries
    });
  }

  function usageRecord(key, state) {
    const source = state || usageState();
    return source.entries[key] || null;
  }

  function usageScore(key, queryIsEmpty, state) {
    const record = usageRecord(key, state);
    if (!record)
      return 0;

    const launchCountScore = Math.min(90, Math.floor(Math.log(record.launchCount + 1) * 36));
    const ageDays = Math.max(0, (Date.now() - record.lastLaunchedAt) / 86400000);
    const recencyScore = record.lastLaunchedAt > 0 ? Math.max(0, Math.floor(140 - ageDays * 18)) : 0;
    const totalScore = launchCountScore + recencyScore;
    return queryIsEmpty ? totalScore : Math.round(totalScore / 20);
  }

  function boostScore(record, queryIsEmpty) {
    if (!LauncherSearchPolicy.matchesCuration(record, boostedLookup))
      return 0;
    return queryIsEmpty ? boostedEntryScore : Math.round(boostedEntryScore / 2);
  }

  function recordLaunch(entry) {
    if (!entry)
      return;

    const state = usageState();
    const key = entryKey(entry);
    const record = state.entries[key] || {
      launchCount: 0,
      lastLaunchedAt: 0,
      lastLaunchSerial: 0
    };
    const serial = Math.max(1, nonNegativeInteger(state.nextSerial));
    state.entries[key] = {
      launchCount: nonNegativeInteger(record.launchCount) + 1,
      lastLaunchedAt: Date.now(),
      lastLaunchSerial: serial
    };
    state.nextSerial = serial + 1;
    saveUsageState(state);
    scheduleRefresh();
  }

  function refreshNow() {
    refreshScheduled = false;
    if (!LauncherSearchPolicy.curationListMatchesSnapshot(hiddenEntries, hiddenEntriesSnapshot))
      hiddenLookupDirty = true;
    if (!LauncherSearchPolicy.curationListMatchesSnapshot(boostedEntries, boostedEntriesSnapshot))
      boostedLookupDirty = true;
    if (entryCacheDirty)
      rebuildEntryCache();
    if (hiddenLookupDirty)
      rebuildHiddenLookup();
    if (boostedLookupDirty)
      rebuildBoostedLookup();

    const parsedQuery = LauncherSearchPolicy.parseQuery(query);
    const effectiveQuery = parsedQuery.text;
    const queryIsEmpty = effectiveQuery === "";
    const queryWords = LauncherSearchPolicy.searchWords(effectiveQuery);
    const usage = usageState();
    const ranked = [];

    for (let index = 0; index < cachedEntryRecords.length; index += 1) {
      const record = cachedEntryRecords[index];
      if (!parsedQuery.includeHidden && LauncherSearchPolicy.matchesCuration(record, hiddenLookup))
        continue;

      const textScore = queryIsEmpty ? 0 : LauncherSearchPolicy.scoreEntryText(record, effectiveQuery, queryWords);
      if (!queryIsEmpty && textScore < 0)
        continue;

      const usagePoints = usageScore(record.key, queryIsEmpty, usage);
      const boostPoints = boostScore(record, queryIsEmpty);
      const usageEntry = usageRecord(record.key, usage);
      record.score = textScore + usagePoints + boostPoints;
      record.textScore = textScore;
      record.usage = usagePoints;
      record.boost = boostPoints;
      record.lastLaunchSerial = usageEntry ? usageEntry.lastLaunchSerial : 0;
      ranked.push(record);
    }

    ranked.sort(LauncherSearchPolicy.compareRanked);

    const limited = [];
    const resultLimit = Math.min(ranked.length, limit);
    for (let i = 0; i < resultLimit; i += 1) {
      limited.push(ranked[i].entry);
    }

    if (!LauncherSearchPolicy.sameEntryList(results, limited))
      results = limited;
  }

  onQueryChanged: scheduleRefresh()
  onLimitChanged: scheduleRefresh()
  onHiddenEntriesChanged: {
    hiddenLookupDirty = true;
    scheduleRefresh();
  }
  onBoostedEntriesChanged: {
    boostedLookupDirty = true;
    scheduleRefresh();
  }
  Component.onCompleted: scheduleRefresh()

  Connections {
    target: DesktopEntries

    function onApplicationsChanged() {
      root.invalidateEntryCache();
    }
  }
}
