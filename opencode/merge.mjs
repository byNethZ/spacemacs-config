import { readFileSync, writeFileSync } from 'node:fs';

const [source, fragment, output] = process.argv.slice(2);
const config = JSON.parse(readFileSync(source, 'utf8'));
const overlay = JSON.parse(readFileSync(fragment, 'utf8'));
const object = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);
function merge(base, patch) {
  for (const [key, value] of Object.entries(patch)) {
    base[key] = object(base[key]) && object(value) ? merge(base[key], value) : value;
  }
  return base;
}

config.mcp ??= {};
if (!config.mcp.context7 && !config.mcp.servers?.context7) {
  config.mcp.context7 = { enabled: true, type: 'remote', url: 'https://mcp.context7.com/mcp' };
}
// A native GitHub server takes precedence over a legacy entry on other machines.
if (config.mcp.servers?.github) {
  const github = overlay.mcp.github;
  config.mcp.servers.github.headers = {
    ...config.mcp.servers.github.headers,
    'X-MCP-Toolsets': github.headers['X-MCP-Toolsets'],
  };
  delete overlay.mcp.github;
}
// Keep explicit local enablement decisions when reapplying the bootstrap.
for (const [name, server] of Object.entries(overlay.mcp.servers)) {
  if (Object.hasOwn(config.mcp.servers?.[name] ?? {}, 'disabled')) delete server.disabled;
}
merge(config, overlay);

const legacy = config.mcp.engram;
const native = config.mcp.servers.engram;
if (legacy && native && native.enabled !== false && native.disabled !== true &&
    JSON.stringify(legacy) === JSON.stringify({ command: native.command, type: native.type })) {
  delete config.mcp.engram;
}

const escapes = { '<': '\\u003c', '>': '\\u003e', '&': '\\u0026' };
writeFileSync(output, JSON.stringify(config, null, 2).replace(/[<>&]/g, (c) => escapes[c]) + '\n', { mode: 0o600 });
