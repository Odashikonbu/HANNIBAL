# HANNIBAL の翻訳

`<言語コード>.json` が言語ごとの翻訳元。コードは Cyberpunk 2077 のテキスト言語に合わせている。日本語は `jp-jp`、韓国語は `kr-kr`、チェコ語は `cz-cz`。英語がゲーム外ロケールのフォールバック。

`ui` は通知、捕食操作、RCF とデバッグ画面の文言。英語と日本語の `assets` は装備・食品・ステータス効果の表示文を直接収録している。他言語は `Head`、`BD`、`Flesh`、`Blood`、`stats` などから同じ表示文を生成する。肉片・血液の名前にある `{group}` は所属名に置き換わる。所属の固有名詞は言語ファイルごとに上書きできる。

翻訳変更後は `python -X utf8 tools/catalog.py` を実行する。生成先は `build/m2data`。Codeware 用の言語別スクリプトは配布時に `r6/scripts/Hannibal/Localization`、アイテム等の表示文は ArchiveXL 用の `Hannibal.archive` に入る。生成・検証手順は [テスト記録](../docs/TESTING.md) を参照。
