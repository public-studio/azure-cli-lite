# azure-cli-lite

A small Windows command-line tool that implements the Azure CLI authentication commands needed by Microsoft Power Automate integrations. It reuses the existing Node.js, MSAL, DPAPI, sign-in, and token-cache implementation from the validated PoC.

This is an Azure CLI-compatible subset, not a replacement for the full Azure CLI. It is not a Microsoft product.

## Requirements

- Windows x64 for the portable launcher.
- No preinstalled Node.js, Python, Git, or administrator privileges are required for the portable launcher.
- The optional npm installation requires Node.js 20 or later and a writable npm global prefix.

## Optional npm installation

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

The installed npm dependency tree measured **5,979,085 bytes** (about **5.98 MB / 5.70 MiB**) with Node.js v24.14.0 and `@azure/msal-node` 7.2.4. This excludes the Node.js runtime. The portable launcher includes its own Node.js runtime.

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

## Legacy temporary launcher (start-az.cmd)

Download **start-az.cmd** from the [download link](https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/start-az.cmd) and double-click it. The same file is in the main branch root. The launcher downloads its setup script to %TEMP% on first use, then downloads the official Node.js Windows x64 LTS ZIP and this package's source and dependencies into %TEMP%\azure-cli-lite\. It opens a regular Command Prompt with the portable node, npm, and az first on that process's PATH.

The first launch needs internet access and takes time to download and expand Node.js and the npm dependencies. Later launches reuse the cached setup script and runtime without downloading or installing them again. If Windows clears %TEMP%, double-click the CMD file again to rebuild the environment. Closing the Command Prompt ends the session; no system Node.js or Azure CLI installation, administrator rights, Python, Git, registry changes, or persistent PATH changes are needed. This launcher is for Windows x64 and is not a Microsoft product.

In the opened Command Prompt, use node --version, npm --version, az login, az account show, and az account get-access-token. As with the npm installation, do not copy access-token values into logs or share them.


## Recommended portable launcher (az.bat)

Download only [az.bat](https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/az.bat) and double-click it to open a dedicated Command Prompt. The first run downloads and expands the official Windows x64 Node.js LTS runtime and azure-cli-lite dependencies. Subsequent runs reuse the installed files.

```cmd
az login
az account show
az account get-access-token --resource https://graph.microsoft.com
node --version
npm --version
npx --version
node server.mjs
```

To use the downloaded BAT directly from another shell, pass arguments (for example, `az.bat account show`). Argument-based execution preserves az output and exit codes without launcher messages on stdout.

The installation directory is `portable-tools` in the parent of the user-level TEMP directory (not the current session's TEMP directory):

```text
C:\Users\local_<username>\portable-tools\
  az.bat
  node.bat
  npm.bat
  npx.bat
  runtime\node\
  runtime\app\
```

Find the actual installation directory in PowerShell:

```powershell
Join-Path (Split-Path ([Environment]::GetEnvironmentVariable('TEMP','User'))) 'portable-tools'
```

The dedicated CMD sets PATH for that process only. To use the commands from other shells by name, optionally add the installation directory to PATH yourself. No persistent environment changes are made by the launcher. The existing npm configuration and authentication cache are unchanged. Initial setup requires internet access; later launches reuse the installed runtime. The older node.bat and start-az.cmd entry points remain available. Do not log access-token values.
