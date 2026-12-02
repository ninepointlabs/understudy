#!/bin/bash

# tests/about_test.sh — About.js and the About page, loaded in node.
#
#   tests/about_test.sh
#
# The page's facts come from the repo's own files (manifest.json, LICENSE,
# the first commit), its privacy text must agree with the README and with
# what bin/understudy and the overlay actually do, and its key must not take
# one the overlay already uses. Reads the repo only.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v node >/dev/null; then
  echo "node is not on PATH; these tests load About.js with it" >&2
  exit 1
fi

FIRST_COMMIT=""
if command -v git >/dev/null && git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
  FIRST_COMMIT="$(LC_ALL=C git -C "$REPO" log --reverse --format=%ad --date=format:'%B %Y' | head -n 1)"
fi

REPO="$REPO" FIRST_COMMIT="$FIRST_COMMIT" node - <<'EOF'
const fs = require("fs")
const path = require("path")
const vm = require("vm")

let pass = 0, fail = 0
function check(desc, cond, detail) {
  if (cond) { console.log("  ok    " + desc); pass++ }
  else { console.log("  FAIL  " + desc + (detail !== undefined ? " (" + JSON.stringify(detail) + ")" : "")); fail++ }
}
function note(text) { console.log("\n" + text) }
const read = (name) => fs.readFileSync(path.join(process.env.REPO, name), "utf8")

// About.js is a QML JavaScript resource; evaluate it the way QML would and
// take what it exports for node.
const sandbox = { module: { exports: {} } }
vm.runInNewContext(read("About.js"), sandbox, { filename: "About.js" })
const About = sandbox.module.exports
const Model = {}
vm.runInNewContext(read("UnderstudyModel.js").replace(/^\.pragma library/m, ""), Model)

// Code lines only: whole-line comments are documentation, not behaviour.
const code = (text) => text.split("\n").filter((l) => !/^\s*(\/\/|#|\*|\/\*)/.test(l)).join("\n")

note("version and name come from manifest.json")
const manifestText = read("manifest.json")
const manifest = JSON.parse(manifestText)
check("version is the manifest's", About.manifestVersion(manifestText) === manifest.version, About.manifestVersion(manifestText))
check("and looks like a version", /^\d+\.\d+\.\d+$/.test(About.manifestVersion(manifestText)))
check("unreadable or odd manifests give no version",
  About.manifestVersion("not json") === "" && About.manifestVersion('{"version":"1.0 <b>"}') === "" && About.manifestVersion("") === "")
check("name is the manifest's", About.NAME === manifest.name, About.NAME)
check("manifest author is Nine Point Labs", manifest.author === "Nine Point Labs", manifest.author)
check("manifest id is unchanged (installs depend on it)", manifest.id === "ninepointlabs.understudy")
check("tagline is the README's first line", read("README.md").split("\n")[2] === About.TAGLINE, About.TAGLINE)
check("the overlay reads manifest.json and LICENSE from the plugin folder",
  /FileView \{ id: manifestFile; path: root\.aboutOpen \? root\.sourceDir \+ "\/manifest\.json"/.test(read("Understudy.qml"))
  && /FileView \{ id: licenseFile; path: root\.aboutOpen \? root\.sourceDir \+ "\/LICENSE"/.test(read("Understudy.qml")))
check("and shows the manifest's version", /version: About\.manifestVersion\(manifestFile\.loaded \? manifestFile\.text\(\) : ""\)/.test(read("Understudy.qml")))

note("license summary and text come from LICENSE")
const license = read("LICENSE")
check("summary", About.licenseSummary(license) === "MIT License, © 2026 Nine Point Labs", About.licenseSummary(license))
const body = About.licenseBody(license)
check("body starts with the license's own words",
  body.startsWith("MIT License\n\nCopyright (c) 2026 Nine Point Labs\n\nPermission is hereby granted"))
check("body has the whole license", body.includes('THE SOFTWARE IS PROVIDED "AS IS"') && body.endsWith("DEALINGS IN THE SOFTWARE."))
check("one line per paragraph", !body.includes("a copy\nof") && body.split("\n\n").length === 5, body.split("\n\n").length)
check("every word of LICENSE is shown, in order", body.split(/\s+/).join(" ") === license.trim().split(/\s+/).join(" "))
check("summary without a copyright line is the first line", About.licenseSummary("\nSome License\n\nterms") === "Some License")

note("facts")
check("made by Nine Point Labs", About.ORGANIZATION === "Nine Point Labs")
check("support address", About.SUPPORT_EMAIL === "help@ninepointlabs.com")
if (process.env.FIRST_COMMIT) check("created is the month of the first commit", About.CREATED === process.env.FIRST_COMMIT, process.env.FIRST_COMMIT)
else console.log("  skip  created vs first commit (no git history)")

note("built with, details and mailto")
check("probed version", About.probedVersion((major, minor) => major === 6 && minor <= 11, 6) === "6.11")
check("probed Quickshell version", About.probedVersion((major, minor) => major === 0 && minor <= 3, 0) === "0.3")
check("nothing probed", About.probedVersion(() => false, 6) === "" && About.probedVersion(null, 6) === "")
const v = { quickshell: "0.3", qt: "6.11", python: "3.14.2" }
check("built with", About.builtWith(v) === "Quickshell 0.3, Qt 6.11, Python 3.14.2", About.builtWith(v))
check("built with, nothing known", About.builtWith({}) === "Quickshell, Qt, Python", About.builtWith({}))
const details = About.details("0.2.0", v, "Hyprland, wayland")
check("details", details === "Understudy 0.2.0\nQuickshell 0.3, Qt 6.11, Python 3.14.2\nHyprland, wayland", details)
const url = About.mailto("0.2.0", details)
check("mailto subject", url.startsWith("mailto:help@ninepointlabs.com?subject=Understudy%200.2.0&body="), url)
check("mailto body is only the signature", decodeURIComponent(url.split("&body=")[1]) === "\n\n--\n" + details)
check("status hands the helper's Python version to the page",
  Model.parseStatus('{"role":"main","python":"3.14.2"}').python === "3.14.2"
  && Model.parseStatus('{"role":"main","python":"<b>"}').python === "" && Model.parseStatus('{"role":"main"}').python === "")
check("the helper's status reports it", /"python": "%d\.%d\.%d" % sys\.version_info\[:3\]/.test(read("bin/understudy")))

note("privacy agrees with the README and the code")
const P = About.PRIVACY
const readme = read("README.md").replace(/\s+/g, " ")
const helper = read("bin/understudy")
const qml = read("Understudy.qml")
check("no telemetry, no Nine Point Labs servers", P.startsWith("No telemetry and no Nine Point Labs servers."))
check("never claims there is no network", !/no network|never connects|offline|nothing leaves/i.test(P))
check("README: a list of names and source URLs, nothing else",
  readme.includes("It carries a list of names and source URLs, nothing else.") && P.includes("a list of names and source URLs, nothing else"))
check("README: no dotfiles, settings, keys or secrets",
  /No dotfiles, app settings, plugin settings, .*keys, SSH or GPG, browser profiles or secrets/.test(readme)
  && P.includes("no dotfiles, app or plugin settings, keys or secrets"))
check("README: never reads Syncthing's config",
  readme.includes("never reads Syncthing's config") && P.includes("never reads Syncthing's config"))
check("README: never removes, downgrades or replaces, never runs sudo on its own",
  readme.includes("It never removes, downgrades or replaces anything") && readme.includes("never runs `sudo` on its own")
  && P.includes("never removes, downgrades or replaces anything, and never runs sudo on its own"))
check("README: install asks in a terminal first",
  readme.includes("Install opens a terminal.") && readme.includes("Continue? [y/N]") && P.includes("only happens when you confirm it in a terminal"))
check("the default folder is the helper's", /^DEFAULT_FOLDER = "~\/Sync\/understudy"$/m.test(helper) && P.includes("(~/Sync/understudy by default)"))
check("export's network check is named (the overlay's export is not --offline)",
  /"ls-remote"/.test(code(helper)) && /root\.run\(\["export", "--json"\]/.test(qml) && P.includes("anonymous git ls-remote"))
check("the overlay's scan stays offline", /\["scan", "--json", "--offline"\]/.test(qml))
check("install's download sources are named", ["pacman mirrors", "the AUR", "Flatpak remotes", "git hosts", "web apps' sites"].every((s) => P.includes(s)))
check("its own files are named", /HOME \/ "\.config"\) \/ "understudy"/.test(helper) && /HOME \/ "\.local\/state"\) \/ "understudy"/.test(helper) && P.includes("~/.config/understudy") && P.includes("~/.local/state/understudy"))
check("no code talks to a server directly (no urllib.request, sockets or http clients)",
  !/urllib\.request|http\.client|import socket|requests\./.test(code(helper)) && !/XMLHttpRequest|fetch\(/.test(code(read("About.js")) + code(read("AboutView.qml")) + code(qml)))

note("the About page")
const view = read("AboutView.qml")
check("About never runs the helper or a command",
  !/Process\s*\{|execDetached|helper|command:/.test(code(view) + code(read("About.js"))))
for (const label of ["Made by", "Created", "License", "Support", "Built with", "PRIVACY", "Copy version details", "Back", "Read it", "Hide", "Email", "Copy"])
  check("shows " + label, view.includes('"' + label + '"'))
check("opening it hides the license again", /onVisibleChanged: \{ root\.showLicense = false/.test(view))
check("Email is a mailto only", /Qt\.openUrlExternally\(About\.mailto\(/.test(view) && (view.match(/openUrlExternally/g) || []).length === 1)
check("Copy puts only the address on the clipboard", /root\.copy\(About\.SUPPORT_EMAIL, "Address"\)/.test(view))

note("keys")
const handler = qml.slice(qml.indexOf("  function handleKey(event)"), qml.indexOf("  function hintsText()"))
check("? and F1 toggle About", /key === Qt\.Key_Question \|\| key === Qt\.Key_F1 \|\| event\.text === "\?"\)\) \{\s*root\.setAbout\(!root\.aboutOpen\)/.test(handler))
check("no other key handler uses ? or F1",
  (handler.match(/Key_Question/g) || []).length === 1 && (handler.match(/Key_F1\b/g) || []).length === 1 && !/Key_Slash/.test(qml)
  && !/Key_Question|Key_F1\b/.test(read("AboutView.qml")))
check("a path being typed keeps ? as text", handler.indexOf('root.promptKind !== ""') < handler.indexOf("Key_Question"))
check("Esc on About goes back to the list", /if \(root\.aboutOpen\) \{[\s\S]*?if \(key === Qt\.Key_Escape\) root\.setAbout\(false\)/.test(handler))
check("and is handled before Esc closes the overlay", handler.indexOf("root.setAbout(false)") < handler.indexOf("else root.dismiss()"))
const hints = qml.slice(qml.indexOf("  function hintsText()"), qml.indexOf("  function emptyText()"))
const hintLines = hints.split("\n").filter((l) => /return "/.test(l))
check("every hint line but the prompt's names ? (about or back)",
  hintLines.filter((l) => !l.includes("? about") && !l.includes("?/esc back")).length === 1, hintLines.length)
check("the header has an About button", /objectName: "aboutButton"[\s\S]{0,400}onClicked: root\.setAbout\(!root\.aboutOpen\)/.test(qml))
check("opening the overlay starts on the list", /function open\(payloadJson\) \{[\s\S]*?root\.aboutOpen = false/.test(qml))

note("it ships")
check("no install script or file list to add About.js and AboutView.qml to (omarchy plugin add clones the repo)",
  !fs.existsSync(path.join(process.env.REPO, "install.sh")) && !("files" in manifest))
check("About.js and AboutView.qml are next to Understudy.qml",
  fs.existsSync(path.join(process.env.REPO, "About.js")) && fs.existsSync(path.join(process.env.REPO, "AboutView.qml")))

console.log("\n" + pass + " passed, " + fail + " failed")
process.exit(fail === 0 ? 0 : 1)
EOF
