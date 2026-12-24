import QtQuick
import Quickshell
import Quickshell.Io

// Shared weather data service (wttr.in) — instantiated once in shell.qml,
// consumed by widgets (clock popup weather row, future weather surfaces).
Item {
    id: root

    property string currentTemp: "--"
    property string feelsLike: "--"
    property string currentDesc: "--"
    property string currentHumidity: "--%"
    property string currentWind: "-- km/h"
    property string currentPrecip: "-- mm"
    property string currentUv: "--"
    property string highTemp: "--"
    property string lowTemp: "--"
    property string sunriseStr: ""
    property string sunsetStr: ""
    property string weatherKind: "cloudy"
    property string shortDesc: ""
    property string currentCity: ""
    property var hourlyData: []
    property var dailyForecast: []
    property bool isNightTime: {
        let h = new Date().getHours();
        return h < 6 || h >= 19;
    }

    readonly property string weatherIconUri: weatherSvgUri(weatherKind, isNightTime)

    function classifyWeatherCode(codeStr, descStr) {
        let code = parseInt(codeStr, 10);
        let d = (descStr || "").toLowerCase();
        if ([200, 386, 389, 392, 395].indexOf(code) !== -1 || d.includes("thunder") || d.includes("storm")) return "thunder";
        if ([179, 182, 185, 227, 230, 323, 326, 329, 332, 335, 338, 368, 371, 374, 377].indexOf(code) !== -1 || d.includes("snow") || d.includes("sleet") || d.includes("blizzard")) return "snow";
        if ([176, 263, 266, 281, 284, 293, 296, 299, 302, 305, 308, 311, 314, 353, 356, 359].indexOf(code) !== -1 || d.includes("rain") || d.includes("shower") || d.includes("drizzle")) return "rain";
        if ([143, 248, 260].indexOf(code) !== -1 || d.includes("fog") || d.includes("mist") || d.includes("haze")) return "fog";
        if (code === 113 || d.includes("sunny") || d.includes("clear")) return "sunny";
        if (code === 116 || d.includes("partly")) return "partly";
        if ([119, 122].indexOf(code) !== -1 || d.includes("cloud") || d.includes("overcast")) return "cloudy";
        return "cloudy";
    }

    function shortLabelForKind(kind, night) {
        if (kind === "sunny") return night ? "Clear" : "Sunny";
        if (kind === "partly") return "Partly";
        if (kind === "cloudy") return "Cloudy";
        if (kind === "rain") return "Rain";
        if (kind === "thunder") return "Storm";
        if (kind === "fog") return "Mist";
        if (kind === "snow") return "Snow";
        return "";
    }

    function weatherSvgUri(kind, night) {
        let cloudFill = "%23e2e8f0";
        let cloudSoft = "%23cbd5e1";
        let cloudFront = "%23f1f5f9";
        let moonCol = "%2393c5fd";
        let sunCol = "%23fbbf24";
        let rainCol = "%2338bdf8";
        let snowCol = "%23bae6fd";

        if (kind === "sunny" && !night) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<circle cx='12' cy='12' r='4.6' fill='" + sunCol + "'/>" +
                   "<g stroke='" + sunCol + "' stroke-width='2' stroke-linecap='round'>" +
                   "<path d='M12 2.2v2.2'/><path d='M12 19.6v2.2'/><path d='M2.2 12h2.2'/><path d='M19.6 12h2.2'/>" +
                   "<path d='m5.1 5.1 1.6 1.6'/><path d='m17.3 17.3 1.6 1.6'/><path d='m18.9 5.1-1.6 1.6'/><path d='m6.7 17.3-1.6 1.6'/>" +
                   "</g></svg>";
        }
        if (kind === "sunny" && night) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M20.2 14.5A8.5 8.5 0 0 1 9.5 3.8a8.5 8.5 0 1 0 10.7 10.7Z' fill='" + moonCol + "'/>" +
                   "<circle cx='17.5' cy='6.5' r='1.1' fill='" + sunCol + "'/>" +
                   "</svg>";
        }
        if (kind === "partly" && !night) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<circle cx='9.2' cy='9.2' r='3.8' fill='" + sunCol + "'/>" +
                   "<g stroke='" + sunCol + "' stroke-width='1.8' stroke-linecap='round'>" +
                   "<path d='M9.2 2.4v1.6'/><path d='M2.4 9.2H4'/><path d='m4.4 4.4 1.2 1.2'/><path d='m14 4.4-1.2 1.2'/>" +
                   "</g>" +
                   "<path d='M17.2 19.2H8.5a4.2 4.2 0 0 1-.4-8.4 5.2 5.2 0 0 1 9.8 1.5 3.5 3.5 0 0 1-.7 6.9Z' fill='" + cloudFront + "'/>" +
                   "</svg>";
        }
        if (kind === "partly" && night) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M13.5 9.8A5 5 0 0 1 8 3.6a5 5 0 1 0 5.5 6.2Z' fill='" + moonCol + "'/>" +
                   "<path d='M17.5 19.2H8.8a4.2 4.2 0 0 1-.4-8.4 5.2 5.2 0 0 1 9.8 1.5 3.5 3.5 0 0 1-.7 6.9Z' fill='" + cloudFill + "'/>" +
                   "</svg>";
        }
        if (kind === "rain") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M17.5 15.2H7.2a4.1 4.1 0 0 1-.4-8.2 5.2 5.2 0 0 1 9.9 1.4 3.4 3.4 0 0 1 .8 6.8Z' fill='" + cloudSoft + "'/>" +
                   "<g stroke='" + rainCol + "' stroke-width='2' stroke-linecap='round'>" +
                   "<path d='M8.5 17.8 7.3 21'/><path d='M12.5 17.8 11.3 21'/><path d='M16.5 17.8 15.3 21'/>" +
                   "</g></svg>";
        }
        if (kind === "thunder") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M17.5 14.8H7.2a4.1 4.1 0 0 1-.4-8.2 5.2 5.2 0 0 1 9.9 1.4 3.4 3.4 0 0 1 .8 6.8Z' fill='" + cloudSoft + "'/>" +
                   "<path d='M13 13.5 9.8 18h3l-1 4 4.2-5.2h-3l1-3.3Z' fill='" + sunCol + "'/>" +
                   "</svg>";
        }
        if (kind === "snow") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M17.5 14.8H7.2a4.1 4.1 0 0 1-.4-8.2 5.2 5.2 0 0 1 9.9 1.4 3.4 3.4 0 0 1 .8 6.8Z' fill='" + cloudFill + "'/>" +
                   "<circle cx='8.5' cy='18.5' r='1.3' fill='" + snowCol + "'/><circle cx='12.5' cy='20' r='1.3' fill='" + snowCol + "'/><circle cx='16' cy='18.2' r='1.3' fill='" + snowCol + "'/>" +
                   "</svg>";
        }
        if (kind === "fog") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<path d='M17.2 13.5H7.2a3.8 3.8 0 0 1-.4-7.6 4.8 4.8 0 0 1 9.2 1.3 3.2 3.2 0 0 1 1.2 6.3Z' fill='" + cloudSoft + "'/>" +
                   "<g stroke='%2394a3b8' stroke-width='2' stroke-linecap='round'><path d='M5 17h14'/><path d='M7 20.5h10'/></g>" +
                   "</svg>";
        }
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
               "<path d='M17.5 18.2H7.2a4.2 4.2 0 0 1-.4-8.4 5.4 5.4 0 0 1 10.2 1.5 3.5 3.5 0 0 1 .5 6.9Z' fill='" + cloudFill + "'/>" +
               "</svg>";
    }

    function formatShortHour(timeVal) {
        let num = parseInt(timeVal, 10) || 0;
        let hr = Math.floor(num / 100);
        if (hr === 0) return "12a";
        if (hr === 12) return "12p";
        return hr > 12 ? ((hr - 12) + "p") : (hr + "a");
    }

    function formatDayLabel(dateStr, idx) {
        if (idx === 0) return "Today";
        if (idx === 1) return "Tomorrow";
        if (!dateStr) return "Day " + (idx + 1);
        let p = dateStr.split("-");
        if (p.length !== 3) return dateStr;
        let dt = new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, parseInt(p[2], 10));
        let names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        return names[dt.getDay()] || dateStr;
    }

    Process {
        id: weatherProc
        command: ["python3", Quickshell.shellPath("scripts/weather-fetch.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (txt.length > 0 && txt.startsWith("{")) {
                    try {
                        let data = JSON.parse(txt);
                        if (data.current_condition && data.current_condition.length > 0) {
                            let current = data.current_condition[0];
                            root.currentTemp = current.temp_C || "--";
                            root.feelsLike = current.FeelsLikeC || root.currentTemp;
                            root.currentDesc = (current.weatherDesc && current.weatherDesc[0]) ? current.weatherDesc[0].value.trim() : "Clear";
                            root.currentHumidity = (current.humidity || "0") + "%";
                            root.currentWind = (current.windspeedKmph || "0") + " km/h";
                            root.currentPrecip = (current.precipMM || "0") + " mm";
                            root.currentUv = current.uvIndex || "0";

                            let kind = root.classifyWeatherCode(current.weatherCode, root.currentDesc);
                            root.weatherKind = kind;
                            root.shortDesc = root.shortLabelForKind(kind, root.isNightTime);
                        }

                        if (data.nearest_area && data.nearest_area.length > 0) {
                            let area = data.nearest_area[0];
                            let cName = (area.areaName && area.areaName[0]) ? area.areaName[0].value : "";
                            if (!cName && area.region && area.region[0]) cName = area.region[0].value;
                            if (cName) root.currentCity = cName;
                        }

                        if (data.weather && data.weather.length > 0) {
                            let today = data.weather[0];
                            root.highTemp = today.maxtempC || "--";
                            root.lowTemp = today.mintempC || "--";
                            if (today.astronomy && today.astronomy.length > 0) {
                                root.sunriseStr = today.astronomy[0].sunrise || "";
                                root.sunsetStr = today.astronomy[0].sunset || "";
                            }

                            let todayHourly = today.hourly || [];
                            let hData = [];
                            for (let i = 0; i < todayHourly.length; i++) {
                                let h = todayHourly[i];
                                hData.push({
                                    hourNum: Math.floor((parseInt(h.time, 10) || 0) / 100),
                                    time: root.formatShortHour(h.time),
                                    temp: parseInt(h.tempC, 10) || 0
                                });
                            }
                            root.hourlyData = hData;

                            let days = [];
                            let minAll = 999;
                            let maxAll = -999;
                            let count = Math.min(3, data.weather.length);
                            for (let d = 0; d < count; d++) {
                                let w = data.weather[d];
                                let lo = parseInt(w.mintempC, 10);
                                let hi = parseInt(w.maxtempC, 10);
                                if (!isNaN(lo) && lo < minAll) minAll = lo;
                                if (!isNaN(hi) && hi > maxAll) maxAll = hi;
                                let midSlot = (w.hourly && w.hourly.length > 4) ? w.hourly[4] : (w.hourly && w.hourly[0] ? w.hourly[0] : null);
                                let dDesc = midSlot && midSlot.weatherDesc && midSlot.weatherDesc[0] ? midSlot.weatherDesc[0].value : "";
                                let dCode = midSlot ? midSlot.weatherCode : "116";
                                days.push({
                                    label: root.formatDayLabel(w.date, d),
                                    low: isNaN(lo) ? 0 : lo,
                                    high: isNaN(hi) ? 0 : hi,
                                    kind: root.classifyWeatherCode(dCode, dDesc)
                                });
                            }
                            let span = Math.max(1, maxAll - minAll);
                            for (let d = 0; d < days.length; d++) {
                                days[d].startPct = (days[d].low - minAll) / span;
                                days[d].widthPct = Math.max(0.12, (days[d].high - days[d].low) / span);
                            }
                            root.dailyForecast = days;
                        }
                    } catch(e) {}
                }
            }
        }
    }

    Timer {
        interval: 1800000 // 30 mins
        running: true
        repeat: true
        onTriggered: {
            if (!weatherProc.running) weatherProc.running = true;
        }
    }
}
