.pragma library
.import Quickshell as QS

// Shared hero/franchise icon resolution — single source of truth for
// MediaWidget, DesktopMediaWidget and WorkspacesWidget (window + tab titles).
// Add a new hero in ONE place and every surface picks it up.

var ICONS = "file://" + QS.Quickshell.env("HOME") + "/.local/share/icons/";

// Single-regex-chain resolver for media players (title+artist+album blob).
function iconUri(t) {
    if (!t) return "";
    t = t.normalize("NFC");
    if (/marvel zombi|zombi(?:e)?s marvel/i.test(t)) return ICONS + "marvelzombies.png";
    if (/\biron.?man\b|tony stark|arc reactor|stark industries/i.test(t)) return ICONS + "ironman.png";
    if (/\bthor\b|ragnarok|love and thunder|mjolnir|mjölnir|asgard|god of thunder/i.test(t)) return ICONS + "thor.png";
    if (/\bvenom\b|symbiote|eddie brock|let there be carnage/i.test(t)) return ICONS + "venom.png";
    if (/\bdeadpool\b|wade wilson|merc with a mouth/i.test(t)) return ICONS + "deadpool.png";
    if (/black.?panther|wakanda|t'?challa|\bshuri\b/i.test(t)) return ICONS + "blackpanther.png";
    if (/\bloki\b|god of mischief|time variance authority/i.test(t)) return ICONS + "loki.png";
    if (/daredevil|dare devil|matt murdock|hell'?s kitchen/i.test(t)) return ICONS + "daredevil.png";
    if (/star.?wars|mandalorian|\bgrogu\b|skywalker|darth vader|obi.?wan|\bkenobi\b|ahsoka|death star|millennium falcon|lightsaber|clone wars|boba fett|\b(?:sith|vader|jedi|yoda|andor)\b/i.test(t)) return ICONS + "starwars.png";
    if (/\bporsche\b|\btaycan\b|gt3 rs|911 gt3|\bpanamera\b|\bcayman\b|\bboxster\b|\bmacan\b/i.test(t)) return ICONS + "porsche.png";
    if (/\bthanos\b|infinity war|infinity gauntlet|\bendgame\b|infinity stones|the snap|el guantelete/i.test(t)) return ICONS + "gauntlet.png";
    if (/\bx.?men\b|professor x|profesor x|\bmagneto\b|\bcyclops\b/i.test(t)) return ICONS + "xmen.png";
    if (/capt?[ai]i?n am[eé]rica|capit[aá]n am[eé]rica|steve rogers|brave new world|winter soldier/i.test(t)) return ICONS + "captainamerica.png";
    if (/fantastic (?:four|4)|(?:4|cuatro) fant[aá]sticos|reed richards|\bgalactus\b|silver surfer/i.test(t)) return ICONS + "fantasticfour.png";
    if (/\bavengers?\b|earth'?s mightiest/i.test(t)) return ICONS + "avengers.png";
    return "";
}

// Checked before every other emblem: a zombie story names the heroes it kills.
var zombiesRule = { keywords: ["marvel zombies", "marvel zombis", "zombies marvel", "zombis marvel"], icon: ICONS + "marvelzombies.png" };

// {keywords, pattern, icon} rules — window titles (WorkspacesWidget heroRules).
var heroRules = [
    { keywords: ["iron man", "ironman", "iron-man", "tony stark", "arc reactor", "stark industries"], icon: ICONS + "ironman.png" },
    { keywords: ["thor ragnarok", "ragnarok", "love and thunder", "mjolnir", "mjölnir", "asgard", "god of thunder"], pattern: /\bthor\b/i, icon: ICONS + "thor.png" },
    { keywords: ["venom", "eddie brock", "symbiote", "let there be carnage", "the last dance"], icon: ICONS + "venom.png" },
    { keywords: ["deadpool", "wade wilson", "merc with a mouth", "deadpool & wolverine", "deadpool and wolverine"], icon: ICONS + "deadpool.png" },
    { keywords: ["black panther", "black-panther", "blackpanther", "wakanda", "t'challa", "tchalla", "shuri"], icon: ICONS + "blackpanther.png" },
    { keywords: ["god of mischief", "time variance authority", "loki season", "loki ep"], pattern: /\bloki\b/i, icon: ICONS + "loki.png" },
    { keywords: ["daredevil", "dare devil", "daredevil: born again", "matt murdock", "hell's kitchen"], icon: ICONS + "daredevil.png" },
    { keywords: ["star wars", "starwars", "star-wars", "mandalorian", "grogu", "skywalker", "darth vader", "obi-wan", "kenobi", "ahsoka", "death star", "millennium falcon", "lightsaber", "clone wars", "boba fett"], pattern: /\b(?:sith|vader|jedi|yoda|andor)\b/i, icon: ICONS + "starwars.png" },
    { keywords: ["porsche", "911 gt3", "taycan", "gt3 rs", "cayman", "boxster", "panamera", "macan"], icon: ICONS + "porsche.png" },
    { keywords: ["thanos", "infinity war", "infinity gauntlet", "endgame", "infinity stones", "the snap", "el guantelete"], icon: ICONS + "gauntlet.png" },
    { keywords: ["x-men", "xmen", "x men", "los mutantes", "professor x", "profesor x", "magneto", "cyclops", "ciclope", "cíclope"], icon: ICONS + "xmen.png" },
    { keywords: ["captain america", "capitan america", "capitán américa", "capitán america", "steve rogers", "brave new world", "winter soldier", "soldado del invierno"], icon: ICONS + "captainamerica.png" },
    { keywords: ["fantastic four", "fantastic 4", "4 fantasticos", "4 fantásticos", "cuatro fantasticos", "cuatro fantásticos", "reed richards", "galactus", "silver surfer"], icon: ICONS + "fantasticfour.png" },
    { keywords: ["avengers", "the avengers", "avengers assemble", "earth's mightiest"], icon: ICONS + "avengers.png" }
];

// Leaner set for browser tab titles (webTabRules hero subset).
var heroTabRules = [
    { keywords: ["iron man", "ironman", "iron-man", "tony stark", "arc reactor"], icon: ICONS + "ironman.png" },
    { keywords: ["thor ragnarok", "ragnarok", "love and thunder", "mjolnir", "mjölnir", "asgard"], pattern: /\bthor\b/i, icon: ICONS + "thor.png" },
    { keywords: ["venom", "eddie brock", "symbiote"], icon: ICONS + "venom.png" },
    { keywords: ["deadpool", "wade wilson"], icon: ICONS + "deadpool.png" },
    { keywords: ["black panther", "blackpanther", "wakanda", "t'challa", "tchalla"], icon: ICONS + "blackpanther.png" },
    { keywords: ["god of mischief", "loki season"], pattern: /\bloki\b/i, icon: ICONS + "loki.png" },
    { keywords: ["daredevil", "dare devil", "matt murdock"], icon: ICONS + "daredevil.png" },
    { keywords: ["star wars", "starwars", "mandalorian", "skywalker", "darth vader", "obi-wan", "ahsoka", "death star", "lightsaber", "boba fett"], pattern: /\b(?:sith|vader|jedi|yoda)\b/i, icon: ICONS + "starwars.png" },
    { keywords: ["porsche", "taycan", "gt3 rs", "911 gt3", "panamera", "cayman", "boxster", "macan"], icon: ICONS + "porsche.png" },
    { keywords: ["thanos", "infinity war", "infinity gauntlet", "endgame", "infinity stones", "the snap", "el guantelete"], icon: ICONS + "gauntlet.png" },
    { keywords: ["x-men", "xmen", "x men", "los mutantes", "professor x", "profesor x", "magneto", "cyclops", "ciclope", "cíclope"], icon: ICONS + "xmen.png" },
    { keywords: ["captain america", "capitan america", "capitán américa", "capitán america", "steve rogers", "brave new world", "winter soldier", "soldado del invierno"], icon: ICONS + "captainamerica.png" },
    { keywords: ["fantastic four", "fantastic 4", "4 fantasticos", "4 fantásticos", "cuatro fantasticos", "cuatro fantásticos", "reed richards", "galactus", "silver surfer"], icon: ICONS + "fantasticfour.png" },
    { keywords: ["avengers", "the avengers"], icon: ICONS + "avengers.png" }
];
