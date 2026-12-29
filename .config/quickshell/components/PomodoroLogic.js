.pragma library

const durations = { focus: 1500, short: 300, long: 900 };
const labels = { focus: "Focus", short: "Short break", long: "Long break", custom: "Custom" };

function isPhase(t) {
    return !!t && (t.kind === "focus" || t.kind === "short" || t.kind === "long");
}

function phaseTimer(timers) {
    return timers.find(isPhase) || null;
}

function mainTimer(timers, segment) {
    const phase = phaseTimer(timers);
    if (phase) return phase;
    if (segment !== "custom") return null;
    return timers.find(t => !isPhase(t)) || null;
}

function dayKey(ms) {
    const d = new Date(ms);
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
}

function focusCount(log, ms) {
    return log && log.date === dayKey(ms) ? (log.count || 0) : 0;
}

function addFocus(log, endedMs) {
    const day = dayKey(endedMs);
    if (log && log.date > day) return log;
    return { date: day, count: focusCount(log, endedMs) + 1 };
}

function nextKind(finishedKind, count) {
    if (finishedKind !== "focus") return "focus";
    return count > 0 && count % 4 === 0 ? "long" : "short";
}

function cycleDots(count) {
    return count > 0 ? (count - 1) % 4 + 1 : 0;
}
