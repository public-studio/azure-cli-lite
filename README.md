# azure-cli-lite

A small Windows command-line tool that implements the Azure CLI authentication commands needed by Microsoft Power Automate integrations. It reuses the existing Node.js, MSAL, DPAPI, sign-in, and token-cache implementation from the validated PoC.

This is an Azure CLI-compatible subset, not a replacement for the full Azure CLI. It is not a Microsoft product.

## Requirements

- Windows
- Node.js 20 or later installed and available as `node` on `PATH`
- Python is not required.
- Administrator privileges are not required when npm's global prefix is writable by the current user.

## Install

```cmd
npm install -g github:public-studio/azure-cli-lite
```

## Supported commands

```cmd
az login [--resource <resource-uri> | --scope <scope> | --resource-type <type>]
az account show
az account show --query tenantId -o tsv
az account get-access-token [--resource <resource-uri> | --scope <scope> | --resource-type <type>] [--output json]
```

`az login` opens the Microsoft sign-in flow. With no target option, the default resource is Azure Resource Manager. `--scope` accepts one or more scopes. Supported `--resource-type` values are `arm`, `aad-graph`, `ms-graph`, `batch`, `data-lake`, `media`, and `oss-rdbms`. When multiple target options are supplied, the implemented precedence is `--scope`, `--resource`, `--resource-type`, then the default resource.

`az account show` returns a minimal account object. The supported query form is `--query tenantId -o tsv` (or `--output tsv`). `az account get-access-token` returns JSON with `accessToken`, expiry, tenant, and token type fields; do not copy token output into logs or share it.

Other Azure CLI commands, account-management features, query expressions, output formats, and options are not implemented. The command behavior is intended for the authentication scenarios listed above; it does not claim full Azure CLI compatibility.

## Cache

The existing implementation stores its MSAL token cache in `%LOCALAPPDATA%\az-auth-node-poc\` and protects it with Windows DPAPI for the current user. The cache is separate from this GitHub repository and is not removed by `npm uninstall`.

## Installed size

The installed npm dependency tree measured **5,979,085 bytes** (about **5.98 MB / 5.70 MiB**) with Node.js v24.14.0 and `@azure/msal-node` 7.2.4. This excludes the Node.js runtime. The command requires Node.js to be installed separately.

## Coexisting with the official Azure CLI

Both tools use the command name `az`. When both are installed, the first matching executable on `PATH` runs. Check the order with:

```cmd
where az
```

## Uninstall

```cmd
npm uninstall -g azure-cli-lite
```

Uninstallation removes the npm package but leaves the per-user DPAPI-protected cache in place.

## Portable launcher

Download **start-az.cmd** from the [download link](https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/start-az.cmd) and double-click it. The same file is in the main branch root. The launcher downloads its setup script to %TEMP% on first use, then downloads the official Node.js Windows x64 LTS ZIP and this package's source and dependencies into %TEMP%\azure-cli-lite\. It opens a regular Command Prompt with the portable node, npm, and az first on that process's PATH.

The first launch needs internet access and takes time to download and expand Node.js and the npm dependencies. Later launches reuse the cached setup script and runtime without downloading or installing them again. If Windows clears %TEMP%, double-click the CMD file again to rebuild the environment. Closing the Command Prompt ends the session; no system Node.js or Azure CLI installation, administrator rights, Python, Git, registry changes, or persistent PATH changes are needed. This launcher is for Windows x64 and is not a Microsoft product.

In the opened Command Prompt, use node --version, npm --version, az login, az account show, and az account get-access-token. As with the npm installation, do not copy access-token values into logs or share them.


## Portable commands (node.bat)

Download only [node.bat](https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/node.bat) and run it once. It reuses the existing portable setup, downloads the official Windows x64 Node.js LTS runtime and the azure-cli-lite dependencies, and generates the four command wrappers. No separate Command Prompt is opened.

The installation directory is `portable-tools` in the parent of the user-level TEMP directory (not the current session's TEMP directory). On RDSH, for example:

```text
C:\Users\local_<username>\portable-tools\
  node.bat
  npm.bat
  npx.bat
  az.bat
  runtime\node\
  runtime\app\
```

Find your installation directory in PowerShell:

```powershell
Join-Path (Split-Path ([Environment]::GetEnvironmentVariable('TEMP','User'))) 'portable-tools'
```

Add that directory to PATH yourself, before any other Node.js or Azure CLI installation. For example, in the current Command Prompt (replace the example path with your own):

```cmd
set "PATH=C:\Users\local_<username>\portable-tools;%PATH%"
node --version
npm --version
npx --version
node server.mjs
az login
az account show
az account get-access-token --resource https://graph.microsoft.com
```

The launcher does not change persistent environment variables, the existing npm configuration, or the existing authentication cache. The wrappers only adjust PATH within their own process so child commands can locate the portable runtime. Initial setup requires internet access; subsequent launches reuse the installed runtime and print no setup messages. If the runtime is removed, run the downloaded node.bat again. Do not log access-token values. The original start-az.cmd launcher remains available.
