"use strict";

const path = require("path");
const vscode = require("vscode");
const { LanguageClient } = require("vscode-languageclient/node");

/** The environment `makils` searches for headers in. */
function makiEnvironment(config) {
  const includes = config.get("includePaths", []);
  if (includes.length === 0) return {};
  return { MAKI_INCLUDE: includes.join(path.delimiter) };
}

/** The language servers, one for each language of the extension. */
const servers = [
  {
    section: "maki",
    language: "maki",
    name: "Maki Language Server",
    command: "makils",
    environment: makiEnvironment,
  },
  {
    section: "ampedPreset",
    language: "amped-preset",
    name: "Amped Preset Language Server",
    command: "presetls",
    environment: () => ({}),
  },
];

/** @type {Map<string, LanguageClient>} */
const clients = new Map();

async function start(server) {
  const config = vscode.workspace.getConfiguration(server.section);
  const command = config.get("server.path", server.command);
  const args = config.get("server.args", []);
  const env = { ...process.env, ...server.environment(config) };
  const run = { command, args, options: { env } };
  const client = new LanguageClient(
    server.section,
    server.name,
    { run, debug: run },
    { documentSelector: [{ scheme: "file", language: server.language }] },
  );
  clients.set(server.section, client);
  try {
    await client.start();
  } catch (error) {
    clients.delete(server.section);
    vscode.window.showErrorMessage(
      `Could not start the ${server.name} (${error.message}). ` +
        `Set ${server.section}.server.path to the ${server.command} executable.`,
    );
  }
}

async function stop(server) {
  const running = clients.get(server.section);
  clients.delete(server.section);
  if (running) await running.stop();
}

async function restart(server) {
  await stop(server);
  await start(server);
}

/** Whether a file of the server's language is open. */
function inUse(server) {
  return vscode.workspace.textDocuments.some(
    (document) => document.languageId === server.language,
  );
}

async function activate(context) {
  // A server starts with the first file of its language, so that someone who
  // writes only one of the two is not asked for the other's executable.
  const startNeeded = () =>
    Promise.all(
      servers
        .filter((server) => !clients.has(server.section) && inUse(server))
        .map(start),
    );
  context.subscriptions.push(
    ...servers.map((server) =>
      vscode.commands.registerCommand(`${server.section}.restartServer`, () =>
        restart(server),
      ),
    ),
    vscode.workspace.onDidOpenTextDocument(startNeeded),
    vscode.workspace.onDidChangeConfiguration(async (event) => {
      for (const server of servers) {
        if (
          clients.has(server.section) &&
          event.affectsConfiguration(server.section)
        ) {
          await restart(server);
        }
      }
    }),
  );
  await startNeeded();
}

async function deactivate() {
  await Promise.all(servers.map(stop));
}

module.exports = { activate, deactivate };
