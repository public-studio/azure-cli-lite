# Power Platform CLI (pac) — Windows 導入・認証手順

実機確認日：2026-12-17。Windows PowerShell、Scoop、ユーザー単位インストール。Microsoft公式 PAC CLI の導入記録であり、azure-cli-lite の機能追加ではない。

## 成功手順

1. .NET SDK を導入（既に導入済みなら省略）。

```powershell
scoop install dotnet-sdk
```

2. Microsoft公式 NuGet ソースを直接指定して PAC を導入。

```powershell
dotnet tool install --global Microsoft.PowerApps.CLI.Tool --source https://api.nuget.org/v3/index.json
```

3. PowerShell を閉じ、新しい PowerShell を開く（PATH の反映）。

4. ブラウザで Microsoft アカウント認証。

```powershell
pac auth create
```

## 実機結果

- .NET SDK 11.0.101、PAC CLI 2.17.1 の導入成功。
- ブラウザ認証成功、既定の Power Platform 環境への接続検証成功、UNIVERSAL 認証プロファイル作成成功。
- VS Code、MSI、NuGet ソースの永続登録は不要だった。
- アクセストークン取得・API 操作は未検証。

## エラーと解決

- `No NuGet sources are defined or enabled`：`dotnet nuget list source` でソース未登録を確認。手順2の `--source` 指定で解決。dnx も同じエラーだった。
- `pac` が認識されない：インストール直後の PowerShell を閉じ、新しいウィンドウで実行して解決。
- `code` が認識されない：VS Code 方式は使用せず、上記手順で成功。

## 補足

現構成では SDK と PAC を残す。SDK 全体が実行時に必須か、代替ランタイム構成で動作するかは未検証。認証情報・トークン・個人識別情報は記録しない。

公式資料：[PAC CLI の .NET Tool 導入](https://learn.microsoft.com/ja-jp/power-platform/developer/howto/install-cli-net-tool)、[dotnet tool install](https://learn.microsoft.com/ja-jp/dotnet/core/tools/dotnet-tool-install)。Scoop はコミュニティ製の導入経路。
