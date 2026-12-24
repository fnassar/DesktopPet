// 🐹 lets the desktop pet react to your code
const vscode = require('vscode');
const { execFile } = require('child_process');

const ERRORS_STICK = 30_000;     // ms errors must stay before it reacts (typing makes temporary ones)
const COOLDOWN = 4 * 60_000;     // ms between angry reactions

let lastFail = 0;
let failing = false;             // pet thinks things are broken
let errorTimer = null;
let reportedErrors = 0;          // error count it last got angry about

// 📨 poke the pet: desktoppet://<kind>  (-g = don't steal focus)
function poke(kind) {
  if (!vscode.workspace.getConfiguration('desktopPet').get('enabled', true)) return;
  execFile('open', ['-g', `desktoppet://${kind}`], () => {});
}

// 😤 something broke (force = skip cooldown)
function fail(force = false) {
  const now = Date.now();
  if (!force && now - lastFail < COOLDOWN) return;
  lastFail = now;
  failing = true;
  poke('fail');
}

// 😆 fixed after being broken
function pass() {
  if (!failing) return;
  failing = false;
  poke('pass');
}

// 🔴 count red-squiggle errors in all files
function countErrors() {
  let n = 0;
  for (const [, diags] of vscode.languages.getDiagnostics()) {
    for (const d of diags) if (d.severity === vscode.DiagnosticSeverity.Error) n++;
  }
  return n;
}

function onDiagnostics() {
  const n = countErrors();
  if (n === 0) {                                  // all clean
    clearTimeout(errorTimer);
    errorTimer = null;
    reportedErrors = 0;
    pass();
    return;
  }
  if (n < reportedErrors) reportedErrors = n;     // getting better
  if (n > reportedErrors && !errorTimer) {        // new errors → wait and see
    errorTimer = setTimeout(() => {
      errorTimer = null;
      const still = countErrors();
      if (still > reportedErrors) { reportedErrors = still; fail(); }
    }, ERRORS_STICK);
  }
}

function activate(context) {
  context.subscriptions.push(
    vscode.languages.onDidChangeDiagnostics(onDiagnostics),

    // 🧪 build/test tasks: exit code 0 = pass, else fail
    vscode.tasks.onDidEndTaskProcess((e) => {
      if (e.exitCode === undefined) return;
      if (e.exitCode === 0) pass(); else fail(true);
    }),

    // Cmd+Shift+P → "Desktop Pet: Test"
    vscode.commands.registerCommand('desktopPet.test', () => poke('angry')),
  );
}

function deactivate() {}

module.exports = { activate, deactivate };
