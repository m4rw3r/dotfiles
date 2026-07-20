.pragma library

const Hidden = 0;
const Peek = 1;
const Expanded = 2;

function state(mode, userPinned, peekForced) {
    return {
        mode,
        userPinned: !!userPinned,
        peekForced: !!peekForced
    };
}

function collapse(hasAttention, peekForced) {
    return state(peekForced || hasAttention ? Peek : Hidden, false, peekForced);
}

function openFromPeek() {
    return state(Expanded, true, false);
}

function openFromControlCenter() {
    return state(Expanded, false, false);
}

function forcePeek() {
    return state(Peek, false, true);
}

function close(hasAttention) {
    return state(hasAttention ? Peek : Hidden, false, false);
}

function open() {
    return state(Expanded, true, false);
}

function toggle(mode, hasAttention) {
    return mode === Expanded ? close(hasAttention) : open();
}

function attentionChanged(mode, hasAttention, userPinned, peekForced) {
    let nextMode = mode;
    if (hasAttention && mode === Hidden)
        nextMode = Peek;
    else if (!hasAttention && mode === Peek && !peekForced)
        nextMode = Hidden;
    return state(nextMode, userPinned, peekForced);
}
