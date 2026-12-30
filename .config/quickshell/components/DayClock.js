.pragma library

// "HH:MM" to seconds since midnight
function secs(time) {
    const p = (time || "0:0").split(":");
    return p[0] * 3600 + p[1] * 60;
}

function clock(s) {
    const two = n => String(n).padStart(2, "0");
    return Math.floor(s / 3600) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60);
}

// Seconds from now to the next time it is that hour, today or tomorrow
function until(time, nowSecs) {
    return (secs(time) - nowSecs + 86400) % 86400;
}

function secondsOf(date) {
    return date.getHours() * 3600 + date.getMinutes() * 60 + date.getSeconds();
}
