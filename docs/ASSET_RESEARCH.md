# M1 バニラ演出の検証

2026-12-29、GOG 2.51。下記は実データ・コード確認済み。ゲーム上の再生、音質、位置、表示濃度はすべて未確認。

## 動作

- 採用したのはプレイヤー自身による通常の一人称しゃがみ。ローカルの `../cyberpunk/cyberpunk/player/psm/locomotionTransitions.swift` と `UI/weapons/crouchIndicator.swift` に Locomotion の切替と監視例がある。`gamePSMLocomotionStates.Crouch` のみを開始条件にし、スライドなどを除外。V の操作で立ち上がれば中断する。移動・姿勢の強制、入力制限、小道具はない。終了後の姿勢は通常操作に従う。
- WkMCP で `memoryresident_1_general.archive` の `base\workspots\player\ground\player_kneel_ground_rh_on_ground__01.workspot` を抽出。内側の `workSequence.loopInfinitely=1`。参照先は `basegame_4_animation.archive` の `base\animations\player\interactive_scene\player_male__kneel__rk_on_ground__01.anims`。クリップ `kneel__rh_on_ground__01` は2.90秒、リグは `base\characters\entities\player\player_man_skeleton.rig`。単体の時間から自動終了は保証できない。両体型での一人称視点、設置位置、他の動作に切り替わった際の所有権が未確認。`StopInDevice(actor)` による強制終了は採用しない。

## 音

- `audio_1_general.archive` の `base\sound\event\eventsmetadata.json` は CR2W。`ui_loot_eat` は Wwise ID 2457311399、ループなし、0.448〜0.508秒、停止イベント指定なし。`../cyberpunk/core/systems/audioSystem.swift` の `PlayItemActionSound` でも Eat に使用。M1 は `AudioSystem.Play` で音だけを0.55、1.55、2.55秒付近に鳴らす。中断で以降の発音を破棄。発音済みの一音は自然終了させ、同名イベントの一括停止を避ける。
- `generic_work_eat_short` は2.326〜3.079秒、`cmn_generic_male_eat_wet` は3.640〜5.016秒。中断後の残響が長くなり得るので保留。

## 画面

- `basegame_4_gamedata.archive` の `base\gameplay\gui\fullscreen\photo_mode\frame\dead_blood_01.inkatlas`。WkMCP `inspect_inkatlas` で `frame` の UV 全域と同ディレクトリの `dead_blood_01.xbm`、`dead_blood_01_1080p.xbm`、`dead_blood_01_720p.xbm` を確認。通常 HUD に追加する非操作の `inkImage` だけを0.95秒ずつフェードさせる。写真モードを起動しない。アトラスの初回読み込み、画面比率、HUD 非表示時は要実測。
- `../cyberpunk/cyberpunk/NPC/components/statusEffectComponent.swift` には `blood_onscreen` の呼び出しもある。持続時間、独立した停止ハンドルが未確認なので使わない。

## 再調査

`find_in_archives` で `archive\pc\content` から該当ファイル名を検索し、`extract_files` で `build/research` に限定抽出。`cr2w_to_json` の結果は `build/meta`。アトラスは直接 `inspect_inkatlas` で確認。ゲーム由来のファイルはステージ対象外。

## M1 返り血と赤いフェード

旧版のオーバーレイ表示を実機で確認。見た目のフィードバックを受け、写真モード用素材をバニラの `base/fx/camera/blood/camera_blood_splatter.effect` に変更。WkMCP で画面用の血液テクスチャを参照するパーティクルを確認した。初回の食事音と同時にカメラ位置で一度生成し、画面全体に薄い赤を約2.3秒でフェードさせる。終了・中断時は生成したエフェクトとフェードを解放する。食事音は引き続き3回。

`staging/m1-97933417/HANNIBAL-M1-Dev.zip` が M1 最終版。隔離コンパイルとZIP照合済み。返り血の見え方と中断時の復帰は実機未検証。

## M2　WkMCP とローカル 2.51 の照合

- `describe_tweak_record` で Items.Tech_02_basic_01 を確認。バニラの `base\gameplay\items\equipment\face\player_face_item.ent` の f1_tech_02_basic_01 の男女 TPP バリアントから `base\characters\appearances\player\items\head\f1_tech_02.app` と `base\characters\garment\player_equipment\head\h1_033_{pma,pwa}_specs__braindance.ent` を確認。名称対応を基に顔装備を複製して EquipmentArea.HeadArmor、AttachmentSlots.Head、ItemType.Clo_Head に変更。実際の頭部表示と干渉は未確認。
- 食品は Items.MediumQualityFood3、飲料は Items.LowQualityDrink1 のアイコン・操作を継承。Interactions.Use は Choice1、Interactions.PickUpBody は Choice2_Hold。専用レコードは既存レコードを上書きしない。
- `BaseStatusEffect.WellFed` と inline0、inline1、inline4、Items.WellFedDuration と inline0 を調査し、独自の package、stat modifier、UI、効果時間に複製。MaxStacks は RTDB.StatusEffect_inline0 経由で1。BaseStats の参照17種を照合。値の解釈と表示は要実機確認。
- Character.maelstrom_base の .affiliation をローカル tweakdb.bin の参照表から取得。WkMCP の tweakdb_resolve は 77546868139 を Factions.Maelstrom と解決。.quest は空の参照。所属は `Affiliation().Type()` と `../cyberpunk/orphans.swift` の gamedataAffiliation 列挙値を使用し、警察は IsCharacterPolice を優先。Wraiths_Former はレイス。未対応の所属はその他、未所属は市民判定または所属不明。
- `../cyberpunk` の timeSkipPopup.swift、hubMenuTimeSkipController.swift、radialHubMenuTimeSkipController.swift、scriptedPuppet.swift、scriptedPuppetPS.swift、NPCPuppet.swift、consumeAction.swift を照合。[設計と限界](ARCHITECTURE.md)を参照。
