import QtQuick
import QtTest
import "../DayClock.js" as DayClock
import "../MediaLogic.js" as MediaLogic
import "../PomodoroLogic.js" as Pomodoro
import "../ReminderUtils.js" as Reminders

TestCase {
    name: "Logic"

    function test_day_clock() {
        compare(DayClock.secs("19:30"), 70200);
        compare(DayClock.secs(""), 0);
        compare(DayClock.clock(2591), "0:43:11");
        compare(DayClock.until("22:00", DayClock.secs("21:30")), 1800);
        compare(DayClock.until("06:00", DayClock.secs("23:00")), 25200);
    }

    // The same rules as occurs_on() in hypr-reminders; tests/test_reminders.py has its half
    function test_occurs_data() {
        const weekly = { date: "2027-01-06", repeat: "weekly", repeat_days: ["WE", "FR"], repeat_until: "2027-01-15", exdates: ["2027-01-08"] };
        return [
            { tag: "one-off", r: { date: "2027-01-05" }, day: [2027, 0, 5], expected: true },
            { tag: "one-off, other day", r: { date: "2027-01-05" }, day: [2027, 0, 6], expected: false },
            { tag: "before it starts", r: weekly, day: [2027, 0, 1], expected: false },
            { tag: "chosen weekday", r: weekly, day: [2027, 0, 13], expected: true },
            { tag: "cancelled day", r: weekly, day: [2027, 0, 8], expected: false },
            { tag: "last day", r: weekly, day: [2027, 0, 15], expected: true },
            { tag: "after the end", r: weekly, day: [2027, 0, 20], expected: false },
            { tag: "biweekly, off week", r: { date: "2027-01-04", repeat: "biweekly" }, day: [2027, 0, 11], expected: false },
            { tag: "weekdays, Saturday", r: { date: "2027-01-01", repeat: "weekdays" }, day: [2027, 0, 2], expected: false },
            { tag: "day 31 in February", r: { date: "2027-01-31", repeat: "monthly" }, day: [2027, 1, 28], expected: true },
            { tag: "leap birthday", r: { date: "2024-02-29", repeat: "yearly" }, day: [2027, 1, 28], expected: true }
        ];
    }
    function test_occurs(data) {
        compare(Reminders.occursOnDate(data.r, new Date(...data.day)), data.expected);
    }

    function test_upcoming() {
        const list = [
            { title: "Read", date: "2027-01-01", time: "21:30", repeat: "daily" },
            { title: "Feed", date: "2027-01-01", time: "7:00", repeat: "daily" },
            { title: "Trip", date: "2027-01-04", all_day: true },
            { title: "Done", date: "2027-01-04", time: "22:00", done: true },
            { title: "Far", date: "2027-03-01", time: "10:00" }
        ];
        const next = Reminders.upcoming(list, new Date(2027, 0, 4, 12, 0), 7);
        compare(next.map(r => r.title + " " + r.date), ["Read 2027-01-04", "Trip 2027-01-04", "Feed 2027-01-05"]);
        compare(list[0].date, "2027-01-01");
    }

    function test_category_data() {
        return [
            { tag: "Check plants - water if dry", category: "Personal", expected: "plants" },
            { tag: "Visit the Colgate plant", category: "", expected: "colgate" },
            { tag: "LeetCode practice", category: "Personal", expected: "leetcode" },
            { tag: "AWS Cloud Architect", category: "Course", expected: "aws" },
            { tag: "Upper A workout", category: "Sport", expected: "sport" },
            { tag: "76ers @ Suns", category: "NBA", expected: "nba" },
            { tag: "Conference Finals", category: "NBA", expected: "nba-playoffs" },
            { tag: "NBA Finals: Game 1", category: "NBA", expected: "nba-finals" }
        ];
    }
    function test_category(data) {
        compare(Reminders.categoryKey(data.category, data.tag, "", ""), data.expected);
    }

    function test_pomodoro() {
        const noon = new Date(2027, 0, 4, 12).getTime(), tomorrow = new Date(2027, 0, 5, 12).getTime();
        let log = null;
        for (let i = 0; i < 4; i++) log = Pomodoro.addFocus(log, noon);
        compare(Pomodoro.focusCount(log, noon), 4);
        compare(Pomodoro.nextKind("focus", 4), "long");
        compare(Pomodoro.nextKind("focus", 5), "short");
        compare(Pomodoro.nextKind("long", 4), "focus");
        compare(Pomodoro.cycleDots(5), 1);
        compare(Pomodoro.addFocus(log, tomorrow).count, 1);
    }

    function test_media_resolved_art_url() {
        compare(MediaLogic.getResolvedArtUrl("", "/tmp/u"), "");
        compare(
            MediaLogic.getResolvedArtUrl("https://i.scdn.co/image/ab67616d0000b273abc123?foo=1", "/tmp/u"),
            "file:///tmp/u/.cache/spotify-covers/ab67616d0000b273abc123.jpg"
        );
        compare(
            MediaLogic.getResolvedArtUrl("https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg", "/tmp/u"),
            "https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg"
        );
        compare(
            MediaLogic.getResolvedArtUrl("https://lh3.googleusercontent.com/abc=w60-h60-l90-rj", "/tmp/u"),
            "https://lh3.googleusercontent.com/abc=w1200-h1200"
        );
        compare(
            MediaLogic.getResolvedArtUrl("https://yt3.ggpht.com/xyz=s64-c", "/tmp/u"),
            "https://yt3.ggpht.com/xyz=s1200"
        );
        compare(
            MediaLogic.getResolvedArtUrl("https://example.com/cover.png", "/tmp/u"),
            "https://example.com/cover.png"
        );
    }

    function test_media_is_logo_artwork() {
        compare(MediaLogic.isLogoArtwork(true, "", false, false, "", false), true);
        compare(MediaLogic.isLogoArtwork(false, "", true, false, "", false), true);
        compare(MediaLogic.isLogoArtwork(false, "file:///poster.jpg", true, false, "", false), false);
        compare(MediaLogic.isLogoArtwork(false, "", true, true, "", false), false);
        compare(MediaLogic.isLogoArtwork(false, "", false, false, "https://images.metahub.space/logo/medium/tt123/img", false), true);
        compare(MediaLogic.isLogoArtwork(false, "", false, false, "https://cdn.example.com/logos/show.png", false), true);
        compare(MediaLogic.isLogoArtwork(false, "", false, false, "https://cdn.example.com/cover.jpg", true), true);
        compare(MediaLogic.isLogoArtwork(false, "", false, false, "https://cdn.example.com/cover.jpg", false), false);
    }

    function test_media_track_detectors() {
        compare(MediaLogic.isF1Track("Monaco Grand Prix Highlights", "F1", ""), true);
        compare(MediaLogic.isF1Track("2026 F1 Qualifying", "Channel", ""), true);
        compare(MediaLogic.isF1Track("Ambient Study Beats", "LoFi", ""), false);

        compare(MediaLogic.isNbaTrack("Lakers vs Celtics", "NBA", ""), true);
        compare(MediaLogic.isNbaTrack("Playoff Basketball Highlights", "", ""), true);
        compare(MediaLogic.isNbaTrack("Midnight Jazz", "Trio", ""), false);

        compare(MediaLogic.isSpiderVerseTrack("Sunflower", "Post Malone", "Into the Spider-Verse"), true);
        compare(MediaLogic.isSpiderVerseTrack("Annihilate", "Metro Boomin", "Across the Spider-Verse"), true);
        compare(MediaLogic.isSpiderVerseTrack("Spider-Man Theme", "Danny Elfman", ""), false);

        compare(MediaLogic.spiderVerseFilmOf("Intro", "", "Into the Spider-Verse"), "into");
        compare(MediaLogic.spiderVerseFilmOf("Am I Dreaming", "", "Across the Spider-Verse"), "across");
        compare(MediaLogic.spiderVerseFilmOf("Trailer", "Beyond the Spider-Verse", ""), "beyond");
        compare(MediaLogic.spiderVerseFilmOf("Miles Morales Suite", "", ""), "");

        compare(MediaLogic.isDoomsdayTrack("Avengers: Doomsday Teaser", "Marvel", ""), true);
        compare(MediaLogic.isDoomsdayTrack("Doctor Doom Theme", "", ""), true);
        compare(MediaLogic.isDoomsdayTrack("MF DOOM - Rapp Snitch Knishes", "", ""), true);
        compare(MediaLogic.isDoomsdayTrack("Kingdom Come", "Coldplay", ""), false);

        compare(MediaLogic.isSeriesTrack(true, "Breaking Bad S01E01", ""), true);
        compare(MediaLogic.isSeriesTrack(true, "Show (2x05)", ""), true);
        compare(MediaLogic.isSeriesTrack(true, "Dark - Season 3", ""), true);
        compare(MediaLogic.isSeriesTrack(false, "Breaking Bad S01E01", ""), false);
        compare(MediaLogic.isSeriesTrack(true, "Interstellar", ""), false);
    }

    function test_media_format_time() {
        compare(MediaLogic.formatTime(0), "0:00");
        compare(MediaLogic.formatTime(-5), "0:00");
        compare(MediaLogic.formatTime(NaN), "0:00");
        compare(MediaLogic.formatTime(65), "1:05");
        compare(MediaLogic.formatTime(3661), "1:01:01");
    }
}
