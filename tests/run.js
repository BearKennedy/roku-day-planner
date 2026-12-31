// Runs tests.brs in a BrightScript interpreter on the PC; no TV needed.
const { spawnSync } = require("child_process");
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const cli = path.join(root, "node_modules", "brs-node", "bin", "brs.cli.js");
// Everything except the files that start the app on a real Roku.
const entryPoints = ["main.brs", "screensaver.brs", "ShowPlanner.brs"];
const sources = fs.readdirSync(path.join(root, "source")).filter((f) => f.endsWith(".brs") && !entryPoints.includes(f));
const files = [...sources.map((f) => path.join("source", f)), path.join("tests", "tests.brs")];

const run = spawnSync(process.execPath, [cli, "--no-sg", "--root", root, ...files], { cwd: root, encoding: "utf8", timeout: 60000 });
const output = run.stdout + run.stderr;
console.log(output);
// A crash prints no RESULT line, so it counts as a failure too.
process.exit(/RESULT passed=\d+ failed=0\b/.test(output) ? 0 : 1);
