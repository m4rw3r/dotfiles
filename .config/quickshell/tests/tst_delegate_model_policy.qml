import QtQuick
import QtTest
import "../core/models/DelegateModelPolicy.js" as DelegateModelPolicy

TestCase {
    name: "DelegateModelPolicy"

    function test_inactiveGating() {
        const values = [{ id: 1 }];
        verify(DelegateModelPolicy.valuesWhenActive(true, values) === values);

        const inactiveValues = DelegateModelPolicy.valuesWhenActive(false, values);
        compare(inactiveValues.length, 0);
        verify(inactiveValues === DelegateModelPolicy.bluetoothDevices(false, values, true));
        verify(inactiveValues === DelegateModelPolicy.audioSinks(false, values));
        verify(inactiveValues === DelegateModelPolicy.trayItemsWithStatus(false, values, "active"));
    }

    function test_bluetoothPartitioning() {
        const connectedFirst = { connected: true, id: 1 };
        const available = { connected: false, id: 2 };
        const connectedSecond = { connected: true, id: 3 };
        const values = [connectedFirst, null, available, connectedSecond];

        const connectedDevices = DelegateModelPolicy.bluetoothDevices(true, values, true);
        compare(connectedDevices.length, 2);
        verify(connectedDevices[0] === connectedFirst);
        verify(connectedDevices[1] === connectedSecond);

        const availableDevices = DelegateModelPolicy.bluetoothDevices(true, values, false);
        compare(availableDevices.length, 1);
        verify(availableDevices[0] === available);
    }

    function test_audioSinkFiltering() {
        const firstSink = { audio: {}, isSink: true, isStream: false, id: 1 };
        const source = { audio: {}, isSink: false, isStream: false, id: 2 };
        const streamSink = { audio: {}, isSink: true, isStream: true, id: 3 };
        const missingAudio = { audio: null, isSink: true, isStream: false, id: 4 };
        const secondSink = { audio: {}, isSink: true, isStream: false, id: 5 };

        const sinks = DelegateModelPolicy.audioSinks(true, [firstSink, source, null, streamSink, missingAudio, secondSink]);
        compare(sinks.length, 2);
        verify(sinks[0] === firstSink);
        verify(sinks[1] === secondSink);
    }

    function test_trayStatusFiltering() {
        const firstActive = { status: "active", id: 1 };
        const passive = { status: "passive", id: 2 };
        const secondActive = { status: "active", id: 3 };

        const activeItems = DelegateModelPolicy.trayItemsWithStatus(true, [firstActive, passive, null, secondActive], "active");
        compare(activeItems.length, 2);
        verify(activeItems[0] === firstActive);
        verify(activeItems[1] === secondActive);
    }
}
