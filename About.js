// Facts and text for the About page (AboutView.qml), kept out of QML so node
// can check them (tests/about_test.sh).
//
// The version comes from manifest.json and the license from LICENSE at run
// time, so neither is copied here and neither can drift from the real file.

var NAME = "Understudy"
var TAGLINE = "Make a second Omarchy laptop match the main one."
var ORGANIZATION = "Nine Point Labs"
var CREATED = "October 2026" // first commit: 2026-10-30
var SUPPORT_EMAIL = "help@ninepointlabs.com"

// Must stay true to the README ("What it does not do", "Safety") and to
// bin/understudy. Network: the overlay's export runs `export --json`, which
// checks theme and plugin URLs with an anonymous `git ls-remote` (scan is
// always --offline); install runs the stock omarchy/pacman/yay/flatpak/git
// commands in a terminal, and those download. Nothing else talks to a server.
var PRIVACY = "No telemetry and no Nine Point Labs servers. Understudy carries a list of names and "
  + "source URLs, nothing else: no dotfiles, app or plugin settings, keys or secrets, and it never "
  + "reads Syncthing's config. On the main laptop, export writes that list to the folder you choose "
  + "(~/Sync/understudy by default) and checks each theme and plugin URL with an anonymous "
  + "git ls-remote, to mark private repos. On the second laptop, installing only happens when you "
  + "confirm it in a terminal; it then downloads from where each item comes from (pacman mirrors, "
  + "the AUR, Flatpak remotes, the themes' and plugins' git hosts, and web apps' sites for their "
  + "icons). It never removes, downgrades or replaces anything, and never runs sudo on its own: "
  + "pacman and yay ask for your password there. Its own settings stay in ~/.config/understudy "
  + "and ~/.local/state/understudy."

// "0.2.0" from manifest.json's text, or "" when it can't be read.
function manifestVersion(text) {
  try {
    var v = JSON.parse(String(text || "")).version
    return typeof v === "string" && /^[0-9A-Za-z.+-]{1,32}$/.test(v) ? v : ""
  } catch (e) {
    return ""
  }
}

// "MIT License, © 2026 Nine Point Labs" from LICENSE's text: its first line
// plus its copyright line, as written there.
function licenseSummary(text) {
  var lines = String(text || "").split("\n")
  var name = ""
  var holder = ""
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (line === "") continue
    if (name === "") name = line
    var m = /^Copyright\s+(?:\(c\)|©)\s*(.+)$/i.exec(line)
    if (m) { holder = "© " + m[1]; break }
  }
  return holder ? name + ", " + holder : name
}

// LICENSE with one line per paragraph, so it wraps to the card's width.
function licenseBody(text) {
  var paras = String(text || "").replace(/\r/g, "").split(/\n\s*\n/)
  var out = []
  for (var i = 0; i < paras.length; i++) {
    var p = paras[i].split(/\s+/).join(" ").trim()
    if (p !== "") out.push(p)
  }
  return out.join("\n\n")
}

// Highest minor version `has(major, minor)` accepts, as "major.minor"
// (Quickshell.hasVersion / hasQtVersion only answer yes or no), or "".
function probedVersion(has, major) {
  if (typeof has !== "function" || !has(major, 0)) return ""
  var minor = 0
  while (minor < 99 && has(major, minor + 1)) minor++
  return major + "." + minor
}

// { quickshell, qt, python } -> "Quickshell 0.3, Qt 6.11, Python 3.14.2".
function builtWith(v) {
  var out = []
  out.push(v && v.quickshell ? "Quickshell " + v.quickshell : "Quickshell")
  out.push(v && v.qt ? "Qt " + v.qt : "Qt")
  out.push(v && v.python ? "Python " + v.python : "Python")
  return out.join(", ")
}

// Version details to paste into a support email.
function details(version, v, desktop) {
  return NAME + " " + (version || "unknown version") + "\n"
    + builtWith(v) + "\n"
    + (desktop || "unknown desktop")
}

function mailto(version, detailText) {
  return "mailto:" + SUPPORT_EMAIL
    + "?subject=" + encodeURIComponent(NAME + " " + (version || ""))
    + "&body=" + encodeURIComponent("\n\n--\n" + detailText)
}

if (typeof module !== "undefined") {
  module.exports = {
    NAME: NAME, TAGLINE: TAGLINE, ORGANIZATION: ORGANIZATION, CREATED: CREATED,
    SUPPORT_EMAIL: SUPPORT_EMAIL, PRIVACY: PRIVACY,
    manifestVersion: manifestVersion, licenseSummary: licenseSummary, licenseBody: licenseBody,
    probedVersion: probedVersion, builtWith: builtWith, details: details, mailto: mailto
  }
}
