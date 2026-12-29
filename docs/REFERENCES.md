# References

Verify local versions before relying on documentation. Record accessed revision/version, relevant symbol/path, and findings.

- WkMCP: https://github.com/Guikingone/WkMCP
- WolvenKit: https://github.com/WolvenKit/WolvenKit
- redscript: https://github.com/jac3km4/redscript
- Codeware: https://github.com/psiberx/cp2077-codeware
- ArchiveXL: https://github.com/psiberx/cp2077-archive-xl
- TweakXL: https://github.com/psiberx/cp2077-tweak-xl
- Redmodding wiki: https://wiki.redmodding.org/cyberpunk-2077-modding/
- Local references: `references/DarkFuture/`, `references/FleshAndChrome/`.

These are starting points, not evidence of specific API or asset behavior. Add exact validated references as research progresses.

## M1 で確認したローカル環境（2026-12-29）

- GOG `N:\GOG\Games\Cyberpunk 2077` の `bin/x64/Cyberpunk2077.exe` は ProductVersion 2.51、FileVersion 3.0.5832351。`vortex.deployment.json` に hardlink と `N:\Vortex Mods\cyberpunk2077` を確認。参照 MOD とステージは .gitignore で除外。
- `red4ext/logs/red4ext-2026-12-29-11-53-40.log` のロード記録は RED4ext 1.32.3、Codeware 1.23.1、ArchiveXL 1.29.5、TweakXL 1.13.2。Codeware の `Scripts/Codeware.Global.reds` で KeyInputEvent、GetInkSystem、ModLog を確認。`engine/tools/scc.exe` と `scc_lib.dll` は Vortex の redscript 0.5.32 とバイト一致。RCF は Vortex 登録の Redscript Config Framework 3.4.3。M1 で使用するのは redscript と Codeware およびその前提 RED4ext。
- WkMCP `wk_status` 成功。cp77tools.exe は `C:\Users\user01\.dotnet\tools`、WkDaemon は WolvenKit.Modkit 10.0.0.0。MCP サーバー自体の版は未確認。[アセット調査](ASSET_RESEARCH.md)に操作と結果を記録。
- `game_probe(includeLive=false)` は game not running、bridge offline、partial / broken。既存の “Script validation failed (often Codeware/stale cache).” は `r6/logs/redscript_rCURRENT.log` の GangRetaliation と ECCNative のキャスト警告2件で、同ログは Compilation complete。`ARP-debug.log` の “crash report” 判定に対し末尾は clean exit。クラッシュの有無は断定せず、環境修復は未実施。HANNIBAL 導入前の記録。
- `../cyberpunk` のローカル参照は 17c62d00（2.5）。`orphans.swift`、`core/blackboard/blackboardDefinitions.swift`、`cyberpunk/UI/fullscreen/settings/settingsMain.swift`、`samples/ink/sampleUIAnimations.swift` で型、選択肢の有無、透明度補間を照合。2.51 の型確認はコピーしたキャッシュで別途実施。[参照 MOD](COMPATIBILITY.md) は M2 で隔離コンパイルまで確認。

## M2 追加参照

- `r6/scripts/RedscriptConfigFramework` の DVRCF_Registry.reds、DVRCF_Provider.reds、DVRCF_HubPopup.reds で登録、スキーマ、再構築、Codeware の GetText を照合。
- THE TRUTH で見つかった処理は [設計](ARCHITECTURE.md) 参照。TweakDB とスクリプト照合は [調査記録](ASSET_RESEARCH.md)、生成・検査手順は [テスト](TESTING.md) に集約。
