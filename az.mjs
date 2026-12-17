#!/usr/bin/env node
import { PublicClientApplication } from '@azure/msal-node';
import { spawn, spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, mkdirSync, renameSync } from 'node:fs';
import { join } from 'node:path';

const clientId = '04b07795-8ddb-461a-bbee-02f9e1bf7b46';
const args = process.argv.slice(2);
const option = name => args.includes(name) ? args[args.indexOf(name) + 1] : undefined;

function resolveTarget() {
  const types = new Map([
    ['arm', 'https://management.azure.com/'],
    ['aad-graph', 'https://graph.windows.net/'],
    ['ms-graph', 'https://graph.microsoft.com/'],
    ['batch', 'https://batch.core.windows.net/'],
    ['data-lake', 'https://datalake.azure.net/'],
    ['media', 'https://rest.media.azure.net'],
    ['oss-rdbms', 'https://ossrdbms-aad.database.windows.net']
  ]);
  const values = {};
  for (let i = 0; i < args.length; i++) {
    const [name, ...rest] = args[i].split('=');
    if (!['--resource', '--scope', '--resource-type'].includes(name)) continue;
    const inline = rest.length ? rest.join('=') : undefined;
    const list = inline === undefined ? [] : [inline];
    if (inline === undefined) {
      while (i + 1 < args.length && !args[i + 1].startsWith('-')) {
        list.push(args[++i]);
        if (name !== '--scope') break;
      }
    }
    if (!list.length || list.some(v => !v)) throw new Error('Invalid authentication argument');
    values[name] = list;
  }
  const type = values['--resource-type']?.[0];
  if (type && !types.has(type)) throw new Error('Invalid resource type');
  const explicitScopes = values['--scope'];
  const resource = explicitScopes
    ? (explicitScopes[0].includes('/') ? explicitScopes[0].slice(0, explicitScopes[0].lastIndexOf('/')) : 'https://graph.microsoft.com')
    : (values['--resource']?.[0] ?? types.get(type) ?? types.get('arm'));
  return {resource, scope: explicitScopes ?? [resource + '/.default']};
}
const output = value => console.log(JSON.stringify(value));

function dpapi(mode, text) {
  const method = mode === 'protect' ? 'Protect' : 'Unprotect';
  const command = "$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.Security; " +
    "$b=[Convert]::FromBase64String([Console]::In.ReadToEnd()); " +
    "$r=[Security.Cryptography.ProtectedData]::" + method + "($b,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser); " +
    "[Console]::Write([Convert]::ToBase64String($r))";
  const result = spawnSync('powershell.exe', ['-NoProfile','-NonInteractive','-Command',command], {
    input: Buffer.from(text).toString('base64'), encoding: 'utf8', windowsHide: true, timeout: 15000
  });
  if (result.status !== 0 || !result.stdout) throw new Error('DPAPI cache operation failed');
  return Buffer.from(result.stdout.trim(), 'base64');
}

async function main() {
  if (!args.length || args.includes('--help') || args.includes('-h')) {
    console.log('az login | az account show [--query tenantId -o tsv] | az account get-access-token --resource https://service.flow.microsoft.com --output json');
    return;
  }
  const {resource, scope} = resolveTarget();
  const dir = join(process.env.LOCALAPPDATA, 'az-auth-node-poc');
  const file = join(dir, clientId + '.dpapi');
  const cachePlugin = {
    async beforeCacheAccess(ctx) {
      if (existsSync(file)) ctx.tokenCache.deserialize(dpapi('unprotect', readFileSync(file)).toString('utf8'));
    },
    async afterCacheAccess(ctx) {
      if (!ctx.cacheHasChanged) return;
      mkdirSync(dir, {recursive:true});
      const temp = file + '.' + process.pid + '.tmp';
      writeFileSync(temp, dpapi('protect', Buffer.from(ctx.tokenCache.serialize())));
      renameSync(temp, file);
    }
  };
  const app = new PublicClientApplication({
    auth: {clientId, authority: 'https://login.microsoftonline.com/organizations'},
    cache: {cachePlugin}
  });
  const accountInfo = account => ({tenantId: account.tenantId, user: {name: account.username, type: 'user'}});
  if (args[0] === 'login') {
    const result = await app.acquireTokenInteractive({
      scopes: scope,
      openBrowser: async url => {
        const child = spawn('rundll32.exe', ['url.dll,FileProtocolHandler', url], {detached:true, stdio:'ignore'});
        await new Promise((resolve,reject) => {child.once('spawn',resolve);child.once('error',reject);});
        child.unref();
      },
      successTemplate: 'Sign-in completed. You may close this window.'
    });
    if (!result?.accessToken || !result.account) throw new Error('No access token received');
    output({signedIn:true, resource, expiresOn:result.expiresOn?.toISOString()});
    return;
  }
  if (args[0] !== 'account' || !['show','get-access-token'].includes(args[1])) throw new Error('Unsupported command');
  const accounts = await app.getTokenCache().getAllAccounts();
  if (accounts.length !== 1) throw new Error(accounts.length ? 'Multiple accounts' : 'Not signed in; run az login');
  const account = accounts[0];
  if (args[1] === 'show') {
    if (option('--query') === 'tenantId' && (option('-o') ?? option('--output')) === 'tsv') console.log(account.tenantId);
    else output(accountInfo(account));
    return;
  }
  const result = await app.acquireTokenSilent({account,scopes:scope,authority:'https://login.microsoftonline.com/'+account.tenantId});
  if (!result?.accessToken || !result.expiresOn) throw new Error('No access token received');
  output({accessToken:result.accessToken,expiresOn:result.expiresOn.toISOString(),expires_on:Math.floor(result.expiresOn.getTime()/1000),tenant:account.tenantId,tokenType:'Bearer'});
}
main().catch(e => {
  // Never emit raw MSAL response objects, token values, or auth URLs.
  const code = e.errorCode || (e.message?.match(/AADSTS\d+/)?.[0]);
  console.error(code ? 'Authentication failed: '+code : e.message?.startsWith('Not signed in') || e.message?.startsWith('Multiple accounts') ? e.message : 'PoC operation failed');
  process.exitCode=1;
});
