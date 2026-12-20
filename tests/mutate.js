#!/usr/bin/env node
// Mutation check: plants each entry of tests/mutations.json, one at a time,
// on a scratch copy of the repo, and expects the test suite to fail.
// A mutant the suite survives is behaviour no test really covers.
//
//   node tests/mutate.js            node and script tests (about a second each)
//   node tests/mutate.js --all      also the widget test (tests/widget.test.sh, ~5 min each;
//                                   a suite command is given up on after 15 min)
//   node tests/mutate.js --confirm  run each kill's suite again: a check that
//                                   doesn't fail twice is FLAKY, not a kill
//   node tests/mutate.js <name>...  only these mutants
//
// It copies only files git knows about (`git add` new test files first),
// runs the unmutated suite first and stops if that fails (a red baseline
// would count every mutant as killed), and names the checks that killed each
// mutant. A suite stopped for time is a TIMEOUT, never a kill. The working
// copy is never touched.
"use strict"
const fs = require("fs")
const os = require("os")
const path = require("path")
const { execFileSync, spawnSync } = require("child_process")

const repo = path.resolve(__dirname, "..")
const args = process.argv.slice(2)
const all = args.includes("--all")
const confirm = args.includes("--confirm")
const only = args.filter((arg) => !arg.startsWith("--"))
const mutants = JSON.parse(fs.readFileSync(path.join(__dirname, "mutations.json"), "utf8"))
  .filter((mutant) => only.length === 0 || only.includes(mutant.name))

function copyRepo() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "transom-mutant-"))
  const files = execFileSync("git", ["ls-files", "-z"], { cwd: repo, encoding: "utf8" }).split("\0").filter(Boolean)
  for (const file of files) {
    const from = path.join(repo, file)
    if (!fs.existsSync(from)) continue
    fs.mkdirSync(path.join(dir, path.dirname(file)), { recursive: true })
    fs.copyFileSync(from, path.join(dir, file))
    fs.chmodSync(path.join(dir, file), fs.statSync(from).mode)
  }
  return dir
}

// Whether a file still parses: a mutant that doesn't is "BROKEN", never a
// kill (a test that fails on load proves nothing about the behaviour).
// Checked against the unmutated file too, since a file the check can't read
// (a .pragma library) says nothing either way.
function parses(file) {
  const ext = path.extname(file)
  if (ext === ".json") {
    try { JSON.parse(fs.readFileSync(file, "utf8")); return true } catch (error) { return false }
  }
  if (ext === ".js") return spawnSync("node", ["--check", file]).status === 0
  if (ext === ".qml") {
    const run = spawnSync("/usr/lib/qt6/bin/qmllint", ["--bare", file], { encoding: "utf8" })
    return !/\[syntax\]/.test((run.stdout || "") + (run.stderr || ""))
  }
  return spawnSync("bash", ["-n", file]).status === 0
}

// Runs the suite in dir: { passed, failures: [names of failed checks],
// timedOut }. A suite stopped for time proves nothing either way.
function runSuite(dir) {
  const commands = [["node", ["tests/run.js"]], ["bash", ["tests/scripts.test.sh"]]]
  if (all) commands.push(["bash", ["tests/widget.test.sh"]])
  const failures = []
  let timedOut = false
  for (const [command, commandArgs] of commands) {
    const run = spawnSync(command, commandArgs, { cwd: dir, encoding: "utf8", timeout: 900000 })
    if (run.error && run.error.code === "ETIMEDOUT") timedOut = true
    const out = (run.stdout || "") + (run.stderr || "")
    for (const line of out.split("\n")) {
      const match = line.match(/^(?:FAIL|not ok -) (.*)/)
      if (match) failures.push(match[1].trim())
    }
    if (run.status !== 0 && failures.length === 0) failures.push(commandArgs.join(" ") + " exited " + run.status + (run.error ? " (" + run.error.message + ")" : ""))
    // A suite that failed already decides it: the later ones (the widget
    // test, minutes each) would only add names.
    if (failures.length > 0 || timedOut) break
  }
  return { passed: failures.length === 0, failures, timedOut }
}

const baselineDir = copyRepo()
const baseline = runSuite(baselineDir)
fs.rmSync(baselineDir, { recursive: true, force: true })
if (!baseline.passed) {
  console.log("The unmutated suite fails, so no mutant can be judged:\n  " + baseline.failures.join("\n  "))
  process.exit(2)
}

let survivors = 0
for (const mutant of mutants) {
  const dir = copyRepo()
  try {
    const file = path.join(dir, mutant.file)
    const text = fs.readFileSync(file, "utf8")
    const count = text.split(mutant.find).length - 1
    if (count !== 1) {
      console.log("STALE   " + mutant.name + ": the text to change occurs " + count + " times in " + mutant.file)
      survivors++
      continue
    }
    const checkable = parses(file)
    fs.writeFileSync(file, text.replace(mutant.find, mutant.replace))
    if (checkable && !parses(file)) {
      console.log("BROKEN  " + mutant.name + ": the mutant doesn't parse, so it proves nothing (" + mutant.file + ")")
      survivors++
      continue
    }
    const result = runSuite(dir)
    if (result.timedOut) {
      survivors++
      console.log("TIMEOUT " + mutant.name + ": a suite ran out of time, which proves nothing; run it again")
      continue
    }
    if (result.passed) {
      survivors++
      console.log("SURVIVED " + mutant.name + " (" + mutant.why + ")")
      continue
    }
    if (confirm) {
      const again = runSuite(dir)
      if (!result.failures.some(function(name) { return again.failures.indexOf(name) >= 0 })) {
        survivors++
        console.log("FLAKY   " + mutant.name + ": " + result.failures[0] + " failed once, not again")
        continue
      }
    }
    // A mutant whose failures include QML errors may only have stopped the
    // file loading, which proves little about the behaviour: worth a look.
    const loadOnly = result.failures.indexOf("no QML errors") >= 0 ? "  [QML errors: check it loads]" : ""
    console.log("killed   " + mutant.name + "  <- " + result.failures[0] + (result.failures.length > 1 ? " (+" + (result.failures.length - 1) + ")" : "") + loadOnly)
  } finally {
    fs.rmSync(dir, { recursive: true, force: true })
  }
}
console.log("\n" + (mutants.length - survivors) + " of " + mutants.length + " killed")
process.exit(survivors ? 1 : 0)
