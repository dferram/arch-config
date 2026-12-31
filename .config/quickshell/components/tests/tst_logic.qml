import QtQuick
import QtTest
import "../DayClock.js" as DayClock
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
}
