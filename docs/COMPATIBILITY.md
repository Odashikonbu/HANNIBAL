# サバイバル MOD 互換性

2026-12-29 にローカル参照を静的確認。両方とも同梱ライセンス文書は見当たらず、再配布や実装の転用はしない。

## Dark Future

`references/DarkFuture/r6/scripts/Dark Future/` を基準とする。`Main/DFMainSystem.reds` の内部バージョンは 3.0。配布版の細かな番号は不明。redscript、Codeware の import、`Settings/DFSettings.reds` の ModSettings 登録、TweakXL 用 YAML、ArchiveXL 用 XL を確認。必須バージョン一式は未確認。

- `Needs/DFNeedConsumables.reds` は `ItemActionsHelper.ProcessItemAction` の数量あり・なしを両方ラップ。成功かつ Consume / Eat / Drink なら `DFMainSystem.DispatchItemConsumedEvent` が `MainSystemItemConsumedEvent` を送信。`DFNeedSystemNutrition.reds` と `DFNeedSystemHydration.reds` の `OnItemConsumedActual` が各数値を制限付きで反映する。
- `Food` は吐き気時の制限にも使用。`GetConsumableNeedsData` では `DarkFutureConsumableNutrition` と `DarkFutureConsumableNutritionTier1`〜`Tier4` の組で設定値を引く。水分は別の `DarkFutureConsumableHydration` と同名の Tier1〜3。`Food` 単独の栄養付与は期待できない。
- `r6/tweaks/Dark Future/DarkFuture.BaseGameUpdate_ConsumableItemData.yaml` の `Items.MediumQualityFood3` は栄養 Tier3 に加えて objectActions、OnEquip も変更。`Services/DFAnimationService.reds` は同じ消費イベントの noAnimation を参照。標準消費と独自演出の二重再生に注意。`Gameplay/DFModCompatSystem.reds` に `@if(ModuleExists(...))` の利用例あり。外部用の食品登録 API は未確認。

## Flesh & Chrome

`references/FleshAndChrome/` の `r6/storages/RedscriptConfigFramework/FleshAndChrome.card.json` と同名 docs.txt で製品名を確認。参照44ファイル全てが Vortex ステージ `Flesh And Chrome 27988 1.35.2 2026-12-18T02-36Z AgoGgi2ZS` の対応ファイルとバイト一致。最新の同梱 API マーカーは `FleshAndChrome.Api1_35_1`。docs.txt はゲーム 2.31 / 2.5、Codeware、redscript、DigitalVixen Core 5.1.1以上、Redscript Configuration Framework 3.2.1以上、RedFunctions 0.14.2以上を記載。RedLogger は任意。2.51 での互換性は未確認。

- `r6/scripts/FleshAndChrome/FleshAndChrome_Consumables.reds` の同じ2オーバーロードは、戻り値が false でも `FACProcessConsumption` に進む。Consume / Eat / Drink、プレイヤー、アイテム、有効なシステムを確認し、`FACMeal`、`FACSnack`、`FACDrink` 等で分類。`FACGetQualityMultiplier` は専用の品質タグを参照。`r6/tweaks/FleshAndChrome/FAC_Meals.yaml` の同じ食品には `FACMeal` と `FACCommon` が付く。
- `FleshAndChrome.reds` の `QueueConsume` → `RunOp` から食事はエネルギーと消化、軽食はスタミナ、飲料は消化時間などに作用。日次制限あり。`FACHydrationRegenMult` は Sated 等の効果を参照。`FleshAndChrome_External.reds` の `FACExternal` はエネルギー増減等の公開 API。食品消費と同時には呼ばない。

## M2 の実装

`tools/catalog.py` が新規食品に栄養 Tier3 と FACMeal、飲料に水分 Tier2 と FACDrink を付ける。いずれも FACCommon。バニラ由来の食事／飲料アクションを維持し、通常消費時は上流がイベントを処理する。HANNIBAL 側で再送しない。モード解除後も食品タグは残る。

直接捕食の完了時のみ `src/m2/Effects.reds` の条件付きアダプターを呼ぶ。Dark Future は DispatchItemConsumedEvent に各レコードを1回ずつ渡し追加アニメを抑える。Flesh & Chrome は有効時のみ QueueConsume の Meal と Drink を通常品質の係数0.50で各1回投入する。同製品の独立した渇き数値への直接回復は確認できないため、効果と上限は標準の飲食処理に従う。内部値の変更や追加アイテムはない。RCF の検出はモジュールの存在を示し、実行時の設定や適用結果は保証しない。

未導入、各単体、併用で隔離コンパイルを確認。併用時の互換性は未保証。通常食品との比較、拒否時（特に FAC）、消費数量、吐き気、日次上限、休息効果、二重加算、追加演出の有無を実機で切り分ける。
