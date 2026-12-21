"use strict";

const path = require("path");
const vscode = require("vscode");
const { LanguageClient } = require("vscode-languageclient/node");

/** @type {LanguageClient | undefined} */
let client;

/** The server's options from the settings. */
function serverOptions() {
  const config = vscode.workspace.getConfiguration("maki");
  const command = config.get("server.path", "makils");
  const args = config.get("server.args", []);
  const includes = config.get("includePaths", []);
  const env = { ...process.env };
  if (includes.length > 0) {
    env.MAKI_INCLUDE = includes.join(path.delimiter);
  }
  const run = { command, args, options: { env } };
  return { run, debug: run };
}

async function start() {
  client = new LanguageClient(
    "maki",
    "Maki Language Server",
    serverOptions(),
    { documentSelector: [{ scheme: "file", language: "maki" }] },
  );
  try {
    await client.start();
  } catch (error) {
    client = undefined;
    vscode.window.showErrorMessage(
      `Could not start the Maki language server (${error.message}). ` +
        "Set maki.server.path to the makils executable.",
    );
  }
}

async function stop() {
  const running = client;
  client = undefined;
  if (running) await running.stop();
}

async function activate(context) {
  context.subscriptions.push(
    vscode.commands.registerCommand("maki.restartServer", async () => {
      await stop();
      await start();
    }),
    vscode.workspace.onDidChangeConfiguration(async (event) => {
      if (event.affectsConfiguration("maki")) {
        await stop();
        await start();
      }
    }),
  );
  await start();
}

module.exports = { activate, deactivate: stop };
