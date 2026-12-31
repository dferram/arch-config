.pragma library

function occursOnDate(r, dateObj) {
    const dStr = dateObj.getFullYear() + "-" + String(dateObj.getMonth() + 1).padStart(2, "0") + "-" + String(dateObj.getDate()).padStart(2, "0");
    const rep = (r.repeat || "none").toLowerCase();
    if (rep === "" || rep === "none") return r.date === dStr;

    const sp = (r.date || "").split("-");
    if (sp.length !== 3) return false;
    const sUtc = Date.UTC(+sp[0], +sp[1] - 1, +sp[2]);
    const tUtc = Date.UTC(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate());
    if (tUtc < sUtc) return false;

    if (r.repeat_until) {
        const up = r.repeat_until.split("-");
        if (up.length === 3 && tUtc > Date.UTC(+up[0], +up[1] - 1, +up[2])) return false;
    }
    if (Array.isArray(r.exdates) && r.exdates.indexOf(dStr) !== -1) return false;

    const diffDays = Math.round((tUtc - sUtc) / 86400000);
    const dow = dateObj.getDay();
    const dayCodes = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"];
    if (rep === "daily") return true;
    if (rep === "weekdays") return dow >= 1 && dow <= 5;
    if (rep === "weekly") {
        if (Array.isArray(r.repeat_days) && r.repeat_days.length > 0) return r.repeat_days.indexOf(dayCodes[dow]) !== -1;
        return diffDays % 7 === 0;
    }
    if (rep === "biweekly") return diffDays % 14 === 0;
    if (rep === "monthly") {
        const maxDay = new Date(dateObj.getFullYear(), dateObj.getMonth() + 1, 0).getDate();
        return dateObj.getDate() === Math.min(+sp[2], maxDay);
    }
    if (rep === "yearly") {
        if (dateObj.getMonth() + 1 !== +sp[1]) return false;
        const maxDay = new Date(dateObj.getFullYear(), dateObj.getMonth() + 1, 0).getDate();
        return dateObj.getDate() === Math.min(+sp[2], maxDay);
    }
    return false;
}

function dateString(d) {
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
}

// First occurrence of r that is still ahead of now, up to days from today, or "".
function nextOccurrence(r, now, days) {
    if (r.done) return "";
    const today = dateString(now);
    const minute = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
    const passedToday = !r.all_day && !!r.time && r.time.padStart(5, "0") < minute;
    const rep = (r.repeat || "none").toLowerCase();
    if (rep === "none") {
        if (!r.date || r.date < today || (r.date === today && passedToday)) return "";
        return r.date <= dateString(new Date(now.getFullYear(), now.getMonth(), now.getDate() + days)) ? r.date : "";
    }
    for (let off = passedToday ? 1 : 0; off <= days; off++) {
        const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + off);
        if (occursOnDate(r, day)) return dateString(day);
    }
    return "";
}

// The next occurrence of each reminder, soonest first; events without a time close their day.
// The bar island and the desktop widget both read "what is next" from here.
function upcoming(list, now, days) {
    const key = r => r.date + " " + (r.all_day || !r.time ? "99:99" : r.time.padStart(5, "0"));
    return list.map(r => Object.assign({}, r, { date: nextOccurrence(r, now, days) }))
        .filter(r => r.date !== "")
        .sort((a, b) => key(a).localeCompare(key(b)) || (a.title || "").localeCompare(b.title || ""));
}

function toDate(r, dateOverride) {
    const d = (dateOverride || r.date).split("-");
    const t = (r.time || "00:00").split(":");
    return new Date(+d[0], +d[1] - 1, +d[2], +t[0] || 0, +t[1] || 0);
}

// Canonical category classifier — ONE place to add/tune a category.
// Consumers (icon pickers, color maps) switch on the returned key instead of
// re-implementing their own string-matching chains.
// Returns "" when nothing matches.
function categoryKey(cat, title, notes, logo) {
    const c = (cat || "").toLowerCase().trim();
    const t = (title || "").toLowerCase();
    const n = (notes || "").toLowerCase();
    const l = (logo || "").toLowerCase();
    const hay = c + " " + t + " " + n;

    if (c === "sara" || hay.indexOf("sara") !== -1) return "sara";
    // Brand logos picked from the title, whatever the category
    if (/\baws\b/.test(t)) return "aws";
    if (t.indexOf("leetcode") !== -1) return "leetcode";
    if (isPlantCare(t)) return "plants";
    if (c === "marvel" || hay.indexOf("doomsday") !== -1 || hay.indexOf("marvel") !== -1) return "marvel";
    if (c === "f1" || hay.indexOf("formula 1") !== -1 || hay.indexOf("formula1") !== -1 || hay.indexOf("grand prix") !== -1) return "f1";
    if (c === "nba" || c === "basketball" || hay.indexOf("nba") !== -1 || hay.indexOf("basketball") !== -1) {
        if (hay.indexOf("nba finals") !== -1 || hay.indexOf("finales") !== -1 || (hay.indexOf("finals") !== -1 && hay.indexOf("conference") === -1)) return "nba-finals";
        if (hay.indexOf("play-in") !== -1 || hay.indexOf("playin") !== -1 || hay.indexOf("play in") !== -1) return "nba-playin";
        if (hay.indexOf("playoff") !== -1 || hay.indexOf("conference finals") !== -1 || hay.indexOf("semifinal") !== -1) return "nba-playoffs";
        return "nba";
    }
    if (c === "colgate-palmolive" || c === "colgate" || hay.indexOf("colgate") !== -1) return "colgate";
    if (c === "school" || c === "troyanos" || hay.indexOf("escuela") !== -1 || hay.indexOf("troyanos") !== -1 || hay.indexOf("uaq") !== -1) return "school";
    if (c === "bean" || hay.indexOf("bean") !== -1) return "bean";
    if (c === "cumpleaños" || c === "cumpleanos" || c === "birthday" || c === "birthdays" || hay.indexOf("cumpleaños") !== -1 || hay.indexOf("cumpleanos") !== -1 || hay.indexOf("birthday") !== -1) return "birthday";
    if (c === "friends" || c === "amigos" || hay.indexOf("friends") !== -1 || hay.indexOf("amigos") !== -1) return "friends";
    if (c === "personal" || hay.indexOf("personal") !== -1) return "personal";
    if (c === "workshops" || c === "workshop" || hay.indexOf("workshop") !== -1) return "workshops";
    if (c === "projects" || hay.indexOf("project") !== -1) return "projects";
    if (c === "free lance" || c === "free-lance" || c === "freelance" || hay.indexOf("freelance") !== -1 || hay.indexOf("free lance") !== -1 || hay.indexOf("free-lance") !== -1) return "freelance";
    if (c === "sport" || c === "sports" || c === "health" || c === "gym" || c === "fitness" || c === "workout" || c === "deporte" || c === "deportes" || hay.indexOf("gym") !== -1 || hay.indexOf("workout") !== -1 || hay.indexOf("soccer") !== -1 || t.indexOf("run") !== -1) return "sport";
    if (c === "community" || l !== "" || hay.indexOf("figma") !== -1 || hay.indexOf("fof") !== -1 || hay.indexOf("meetup") !== -1 || hay.indexOf("claude") !== -1 || hay.indexOf("anthropic") !== -1 || hay.indexOf("devin") !== -1 || hay.indexOf("cognition") !== -1 || hay.indexOf("gdg") !== -1 || hay.indexOf("devfest") !== -1) {
        if (l === "fof-qro" || hay.indexOf("figma") !== -1 || hay.indexOf("fof") !== -1) return "community-fof-qro";
        if (l === "claude" || hay.indexOf("claude") !== -1 || hay.indexOf("anthropic") !== -1) return "community-claude";
        if (l === "devin" || hay.indexOf("devin") !== -1 || hay.indexOf("cognition") !== -1) return "community-devin";
        if (l === "gdg" || hay.indexOf("gdg") !== -1 || hay.indexOf("google developer") !== -1 || hay.indexOf("devfest") !== -1 || hay.indexOf("google") !== -1) return "community-gdg";
        return "community";
    }
    return "";
}

// "plant" alone could be a factory
function isPlantCare(title) {
    return /\b(water|check)\b.*\bplants?\b|\bplants?\b.*\bwater\b/i.test(title || "");
}

function categoryColor(cat, title) {
    const c = (cat || "").toLowerCase().trim();
    const t = (title || "").toLowerCase();
    if (c === "sara" || t.indexOf("sara") !== -1) return "#ff2d55";
    if (c === "marvel" || t.indexOf("doomsday") !== -1 || t.indexOf("marvel") !== -1) return "#10b981";
    if (c === "f1" || t.indexOf("formula 1") !== -1 || t.indexOf("grand prix") !== -1) return "#E10600";
    if (c === "nba" || c === "basketball" || t.indexOf("basketball") !== -1) return "#1d428a";
    if (c === "colgate-palmolive" || c === "colgate") return "#0067fe";
    if (c === "projects") return "#14b8a6";
    if (c === "workshops" || c === "workshop" || t.indexOf("workshop") !== -1) return "#8b5cf6";
    if (c === "community" || t.indexOf("figma") !== -1 || t.indexOf("meetup") !== -1) return "#f59e0b";
    if (c === "free lance" || c === "free-lance" || c === "freelance") return "#84cc16";
    if (c === "school" || c === "troyanos") return "#a855f7";
    if (c === "personal") return "#f97316";
    if (c === "bean") return "#d98a3c";
    if (c === "cumpleaños" || c === "cumpleanos" || c === "birthday" || c === "birthdays" || t.indexOf("cumpleaños") !== -1 || t.indexOf("cumpleanos") !== -1 || t.indexOf("birthday") !== -1) return "#ec4899";
    if (c === "friends" || c === "amigos" || t.indexOf("friends") !== -1 || t.indexOf("amigos") !== -1) return "#22c55e";
    if (c === "sport" || c === "sports" || c === "health" || c === "gym" || c === "fitness" || c === "workout" || t.indexOf("gym") !== -1 || t.indexOf("workout") !== -1 || t.indexOf("run") !== -1) return "#84cc16";
    return "#38bdf8";
}

function contrastTextColor(col) {
    const c = (typeof col === "string") ? Qt.color(col) : col;
    const lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    return lum > 0.46 ? "#090b10" : "#ffffff";
}
