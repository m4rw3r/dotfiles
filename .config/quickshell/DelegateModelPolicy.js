.pragma library

const emptyValues = [];

function valuesWhenActive(active, values) {
    return active && values ? values : emptyValues;
}

function bluetoothDevices(active, values, connected) {
    if (!active || !values)
        return emptyValues;

    const matchingDevices = [];
    for (let index = 0; index < values.length; index += 1) {
        const device = values[index];
        if (device && !!device.connected === !!connected)
            matchingDevices.push(device);
    }
    return matchingDevices;
}

function audioSinks(active, values) {
    if (!active || !values)
        return emptyValues;

    const sinks = [];
    for (let index = 0; index < values.length; index += 1) {
        const node = values[index];
        if (node && node.audio && node.isSink && !node.isStream)
            sinks.push(node);
    }
    return sinks;
}

function trayItemsWithStatus(active, values, status) {
    if (!active || !values)
        return emptyValues;

    const matchingItems = [];
    for (let index = 0; index < values.length; index += 1) {
        const item = values[index];
        if (item && item.status === status)
            matchingItems.push(item);
    }
    return matchingItems;
}
