import QtQuick
import Quickshell
import "../theme"
import "ReminderUtils.js" as ReminderUtils

// Renders the canonical reminder category icon + exposes its category color.
Item {
    id: root
    Theme { id: theme }

    property string category: ""
    property string title: ""
    property string notes: ""
    property string logo: ""
    property int boxSize: 16

    readonly property color categoryColor: ReminderUtils.categoryColor(category, title)
    readonly property string catLow: (category || "").toLowerCase().trim()
    readonly property string titleLow: (title || "").toLowerCase()
    readonly property string notesLow: (notes || "").toLowerCase()
    readonly property string logoLow: (logo || "").toLowerCase().trim()

    readonly property bool isSara: catLow === "sara" || titleLow.indexOf("sara") !== -1
    readonly property bool isMarvel: catLow === "marvel" || titleLow.indexOf("doomsday") !== -1 || titleLow.indexOf("secret wars") !== -1 || titleLow.indexOf("marvel") !== -1
    readonly property bool isF1: catLow === "f1" || titleLow.indexOf("formula 1") !== -1 || titleLow.indexOf("grand prix") !== -1
    readonly property bool isNba: catLow === "nba" || catLow === "basketball" || titleLow.indexOf("nba") !== -1 || titleLow.indexOf("basketball") !== -1
    readonly property bool isBirthday: catLow === "cumpleaños" || catLow === "cumpleanos" || catLow === "birthday" || catLow === "birthdays" || titleLow.indexOf("cumpleaños") !== -1 || titleLow.indexOf("cumpleanos") !== -1 || titleLow.indexOf("birthday") !== -1
    readonly property bool isFriends: catLow === "friends" || catLow === "amigos" || titleLow.indexOf("friends") !== -1 || titleLow.indexOf("amigos") !== -1
    readonly property bool isCP: catLow === "colgate-palmolive" || catLow === "colgate"
    readonly property bool isSchool: catLow === "school" || catLow === "troyanos"
    readonly property bool isProjects: catLow === "projects"
    readonly property bool isFreelance: catLow === "free lance" || catLow === "free-lance" || catLow === "freelance"
    readonly property bool isPersonal: catLow === "personal"
    readonly property bool isWorkshops: catLow === "workshops" || catLow === "workshop" || titleLow.indexOf("workshop") !== -1
    readonly property bool isCommunity: catLow === "community" || titleLow.indexOf("figma") !== -1 || titleLow.indexOf("meetup") !== -1
    readonly property bool isBean: catLow === "bean"
    readonly property bool isSport: catLow === "sport" || catLow === "sports" || catLow === "health" || catLow === "gym" || catLow === "fitness" || catLow === "workout" || titleLow.indexOf("gym") !== -1 || titleLow.indexOf("workout") !== -1 || titleLow.indexOf("run") !== -1

    readonly property string iconSource: {
        if (isSara) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/holiday-heart.svg";
        if (/\baws\b/.test(titleLow)) return "file://" + Quickshell.shellPath("icons/aws.svg");
        if (titleLow.indexOf("leetcode") !== -1) return "file://" + Quickshell.shellPath("icons/leetcode.svg");
        if (isMarvel) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/marvel.svg";
        if (isF1) return "file:///home/ferram/.local/share/icons/f1.svg";
        if (isCP) return "file:///home/ferram/.local/share/icons/cp.svg";
        if (isSchool) return "file:///home/ferram/.local/share/icons/troyanos.svg";
        if (isBean) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/bean.svg";
        if (isNba) {
            let hay = titleLow + " " + notesLow;
            if (hay.indexOf("nba finals") !== -1 || hay.indexOf("finales") !== -1 || (hay.indexOf("finals") !== -1 && hay.indexOf("conference") === -1))
                return "file:///home/ferram/.local/share/icons/nba-finals.svg";
            if (hay.indexOf("play-in") !== -1 || hay.indexOf("playin") !== -1 || hay.indexOf("play in") !== -1)
                return "file:///home/ferram/.local/share/icons/nba-playin.svg";
            if (hay.indexOf("playoff") !== -1 || hay.indexOf("conference finals") !== -1 || hay.indexOf("semifinal") !== -1)
                return "file:///home/ferram/.local/share/icons/nba-playoffs.svg";
            return "file:///home/ferram/.local/share/icons/nba.svg";
        }
        if (isBirthday) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23ec4899' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M20 21v-8a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8'/><path d='M4 16s.5-1 2-1 2.5 2 4 2 2.5-2 4-2 2.5 2 4 2 2-1 2-1'/><path d='M2 21h20'/><path d='M7 8v3'/><path d='M12 8v3'/><path d='M17 8v3'/><path d='M7 4h.01'/><path d='M12 4h.01'/><path d='M17 4h.01'/></svg>";
        }
        if (isFriends) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2322c55e' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2'/><circle cx='9' cy='7' r='4'/><path d='M22 21v-2a4 4 0 0 0-3-3.87'/><path d='M16 3.13a4 4 0 0 1 0 7.75'/></svg>";
        }
        if (isPersonal) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23f97316' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/></svg>";
        }
        if (isWorkshops) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%238b5cf6' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M2 3h20'/><path d='M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3'/><path d='m7 21 5-5 5 5'/></svg>";
        }
        if (isProjects || isFreelance) {
            const hex = isProjects ? "%2314b8a6" : "%2384cc16";
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + hex + "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>";
        }
        if (isSport) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2384cc16' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M4 9v6'/><path d='M6.5 6.5v11'/><path d='M6.5 12h11'/><path d='M17.5 6.5v11'/><path d='M20 9v6'/></svg>";
        }
        if (isCommunity) {
            if (logoLow === "fof-qro") return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
            if (logoLow === "claude") return "file://" + Quickshell.shellPath("icons/claude.png");
            if (logoLow === "devin") return "file:///home/ferram/.local/share/icons/devin-desktop.png";
            if (logoLow === "gdg") return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
            if (logoLow === "default") return "file://" + Quickshell.shellPath("icons/community-default.svg");
            const full = titleLow + " " + notesLow;
            if (full.indexOf("figma") !== -1 || full.indexOf("fof") !== -1) return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
            if (full.indexOf("claude") !== -1 || full.indexOf("anthropic") !== -1) return "file://" + Quickshell.shellPath("icons/claude.png");
            if (full.indexOf("devin") !== -1 || full.indexOf("cognition") !== -1) return "file:///home/ferram/.local/share/icons/devin-desktop.png";
            if (full.indexOf("gdg") !== -1 || full.indexOf("google developer") !== -1 || full.indexOf("devfest") !== -1 || full.indexOf("google") !== -1) return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
            return "file://" + Quickshell.shellPath("icons/community-default.svg");
        }
        return "";
    }

    implicitWidth: boxSize
    implicitHeight: boxSize
    width: boxSize
    height: boxSize

    Rectangle {
        visible: root.iconSource === ""
        anchors.centerIn: parent
        width: Math.max(7, Math.round(root.boxSize * 0.55))
        height: width
        radius: width / 2
        color: root.categoryColor
    }

    Image {
        visible: root.iconSource !== ""
        anchors.centerIn: parent
        width: root.isMarvel ? Math.round(root.boxSize * 1.15) : root.boxSize
        height: (root.isMarvel || root.isF1 || root.isCP) ? Math.round(root.boxSize * 0.72) : root.boxSize
        source: root.iconSource
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
