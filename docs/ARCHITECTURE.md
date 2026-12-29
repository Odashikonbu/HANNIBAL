# HANNIBAL の構成

## Milestone 1 — presentation
M1 は `src/dev/Trigger.reds` のセッション単位の ScriptableSystem から `src/Presentation.reds` に処理を渡す。専用キーの押下だけを購読し、再押下は中止。ゲーム中の表示文字列はなく、診断は ModLog のみ。

- 1回ごとに新しい Presentation を生成する。Idle → Starting（最大5秒）→ Playing（約3.55秒）→ Cleaning → Idle。しゃがみ状態の変化で開始・中断し、姿勢と入力をゲームに委ねる。
- 操作対象とメインプレイヤーの一致、会話・操作選択肢、シーン、戦闘、乗車、Workspot 等を開始時と各発音前に再確認する。監視は実行中の Blackboard 通知と単発タイマーのみ。死亡、戦闘、メニュー、写真モード、セッション離脱で中止する。
- Cue は対象を弱参照し、再生中の予備タイマーは4.2秒。遅延ハンドルや HUD が取れない場合も共通の Stop に戻す。自分の購読、タイマー、フェード、画像だけを解放する。再入を防ぎ、発音済みの短い音は自然に終わらせる。ゲームの一時停止中の実時間保証はない。

## M2 の状態とイベント

- `src/m2/Mode.reds` の ScriptableSystem に初回付与と解放の2フラグのみ保存。Session/Ready、メニュー終了、通常シーン・移動への復帰時に未付与なら確認。装備は EquipmentSystem の Head スロット0で判定。モード通知は UI_Notifications.WarningMessage の SimpleScreenMessage。
- `TimeskipGameController.Apply` で正の時間と装備を確認し、HubTimeSkipController と RadialHubTimeSkipController の通常待機トークンを除外。OnTimeSkipFinishedEvent 由来の m_timeSkipped を OnCloseAfterFinishing で確認し、同じプレイヤーに新たに HousingStatusEffect.Rested が適用されることを要求する。両イベントは順不同、装備を再確認、許容幅はシミュレーション時間20秒。既存の休息効果の有無だけでは判定しない。休息効果を置き換える MOD や再適用イベントの出ないベッドは未対応の可能性あり。
- `Body.reds` は ScriptedPuppet.OnDied の本体で死亡フラグが立った後に、PS と Health の両方で死亡を確認。気絶、敗北、非人間、子供、クエスト関連、ボス、商人、同行者、シーン中を除外。Quest の明示的な General または空参照のみ許可。参照破損は拒否。IsQuest にはクエスト品も含む。全ストーリー保護対象の判別を保証しない。
- ScriptedPuppetPS の hnbLootAttempted を付与前に立て、失敗時も重複を避けるため自動再試行しない。hnbConsumed は完了時のみ。OnResurrected と生存時の再接続で解除。履歴表や EntityID の恒久登録なし。PS の破棄・再利用時や新規スポーンでの挙動は実機確認が必要。
- Loot の Direct 選択肢にだけ Choice1 を追加し、既存の PickUpBody を維持。競合時は追加しない。視線、姿勢、戦闘、インベントリ空のイベントで更新。使用時と各キューで視線、姿勢、距離、未回収品、運搬や他操作などを再検査。専用キーと常時走査なし。演出用 Meal は M1 の Presentation を継承。プレビューと中断は報酬なし。完了時に再検査後、処理済み記録、非表示、回復、効果、互換処理の順。各エンジン操作の一括ロールバックはない。
- `Effects.reds` は ConsumeAction.CompleteAction と直接捕食で共通の効果表を参照。[任意連携](COMPATIBILITY.md)はモジュールごとに条件コンパイル。対象、タイマー、表示、確認待ち、ログ設定は非永続。離脱時は Stop で一時演出を後始末。
- `Settings.reds` は Redscript Config Framework の DVRCF_Provider を登録。一般とデバッグを分離。ローカライズは Codeware の Language／GroupLabels と ArchiveXL の onscreens。設定は専用ウィジェットを増やさず Label、Toggle、Button と RebuildAfter を使用。

## 非表示と制限

一般人でカメラ固定と捕食が動作した実機報告に基づき、演出を再採用。戦闘後は通常の更新が参照する `m_lastInteractionLayerTag` に Loot が入っていない場合がある。バニラの Loot レイヤーがプレイヤーに対して有効な間、専用イベントで Loot を明示して再評価する。死亡時の再確認は0.25秒刻みで最長3秒に延長し、付与できなかった場合にデバッグログへクエスト所属を記録する。

初回実機試験ではヘッドセットから捕食まで動作し、複数人を倒した際にドロップと捕食候補が揃わない個体が報告された。死亡後の個体イベントで0.25秒ごとに最大4回判定し、肉片と血液の付与成功を別々に記録する。死亡は引き続き PS と Health の両方で確認する。死亡済みでも残る敗北・気絶の StatusEffect は除外条件から外した。以前に処理済みと記録された死体は再付与の対象外。保護対象と非人間の除外は継続する。

捕食開始後は対象を固定し、バニラの AimRequest で死体へ視点を誘導し、FPPCameraComponent.SetZoom で最大値の下限を1.35に設定する。移動制限は GameplayRestriction.NoMovement を継承した専用効果で、最長6秒。演出終了・中断で視点誘導と移動制限を解除し、カメラのズーム値が演出の値のままなら開始前の値へ戻す。演出中は照準の一致に代えて固定した個体の安全性・距離・ルート等を再確認する。実機でのカメラと移動制限の挙動は要検証。

`../THE_TRUTH/src/**/Evidence.reds` の DisposalDevice.HideNPCPermanently ラッパーは特定対象の永久非表示を回避する実装。汎用の安全な消去関数は確認できなかった。HANNIBAL は独自に本体の IVisualComponent.TemporaryHide、SetDisableRagdoll、DisableCollision、InteractionComponent.Toggle を使用。NPCPuppet.OnRagdollDisabledEvent が UpdateCollisionState(true) を呼ぶため、非表示中の死亡個体だけ再度衝突を無効化する。再接続時も安全条件を満たす空の死体に限り再適用。復活時は自分の非表示を解除しバニラの処理に戻す。

エンティティ削除、HideIrreversibly、スポナー操作、永続データ消去はしない。衣装や後から読み込まれる部品、物理、運搬候補、再ロードは未確認。NPCPuppet の ReactionSystem.MarkDeadBody など発見管理には介入しない。隠した後も発見や通報が発生し得る。
