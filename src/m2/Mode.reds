module Hannibal

import Codeware.Localization.LocalizationSystem

public abstract class UI {
  public static func Text(key: String) -> String {
    return LocalizationSystem.GetInstance(GetGameInstance()).GetText("Hannibal." + key);
  }

  public static func Show(message: String) -> Void {
    let notice: SimpleScreenMessage;
    notice.isShown = true;
    notice.duration = 4.00;
    notice.type = SimpleMessageType.Neutral;
    notice.message = message;
    let board = GetAllBlackboardDefs().UI_Notifications;
    GameInstance.GetBlackboardSystem(GetGameInstance()).Get(board).SetVariant(board.WarningMessage, ToVariant(notice), true);
  }
}

public class State extends ScriptableSystem {
  private persistent let issued: Bool;
  private persistent let unlocked: Bool;
  private let sleeping: wref<PlayerPuppet>;
  public let hubToken: wref<inkGameNotificationToken>;
  private let until: Float;
  private let rested: Bool;
  private let finished: Bool;
  public let run: ref<Meal>;
  public let focus: wref<NPCPuppet>;
  public let debugPending: Bool;
  public let confirm: Bool;
  private let ready: Bool;
  private let menuListener: ref<CallbackHandle>;

  public static func Get() -> ref<State> {
    let systems = GameInstance.GetScriptableSystemsContainer(GetGameInstance());
    if !IsDefined(systems) { return null; };
    return systems.Get(n"Hannibal.State") as State;
  }

  public final func Enabled() -> Bool {
    return this.unlocked;
  }

  public final func Busy() -> Bool {
    return IsDefined(this.run) && this.run.Active();
  }

  public final func Stop() -> Void {
    this.debugPending = false;
    if IsDefined(this.run) {
      this.run.Stop("cancel");
    };
    this.run = null;
  }

  public final func Mode(enable: Bool) -> Void {
    let p = GetPlayer(this.GetGameInstance());
    if !IsDefined(p) || p.IsReplacer() || !Equals(p, GetMainPlayer(this.GetGameInstance())) { return; };
    this.Stop();
    this.sleeping = null;
    this.confirm = false;
    this.unlocked = enable;
    if !enable {
      Catalog.Clear(p);
    };
    this.Refresh();
    UI.Show(UI.Text(enable ? "Awake" : "Reset"));
  }

  public final func Refresh() -> Void {
    let game = this.GetGameInstance();
    let player = GetPlayer(game);
    let previous: ref<NPCPuppet> = this.focus;
    let current: ref<NPCPuppet>;
    if IsDefined(player) {
      current = GameInstance.GetTargetingSystem(game).GetLookAtObject(player, true, true) as NPCPuppet;
    };
    this.focus = current;
    if IsDefined(previous) && previous.IsAttached() && !Equals(previous, current) {
      previous.QueueEvent(new HnbRefreshLootChoices());
    };
    if IsDefined(current) && current.IsAttached() {
      current.QueueEvent(new HnbRefreshLootChoices());
    };
  }

  public final func Ready() -> Void {
    this.ready = true;
    let def = GetAllBlackboardDefs().UI_System;
    let ui = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(def);
    if !IsDefined(this.menuListener) {
      this.menuListener = ui.RegisterListenerBool(def.IsInMenu, this, n"MenuChanged");
    };
    this.TryIssue(false);
  }

  private cb func MenuChanged(open: Bool) -> Bool {
    if !open {
      this.TryIssue(false);
      if this.debugPending {
        this.debugPending = false;
        this.Start(null);
      };
    };
  }

  public final func Worn(p: ref<PlayerPuppet>) -> Bool {
    let equipment = EquipmentSystem.GetData(p);
    return IsDefined(equipment) && ItemID.GetTDBID(equipment.GetItemInEquipSlot(gamedataEquipmentArea.Face, 0)) == t"Items.HannibalBD";
  }

  public final func TryIssue(rescue: Bool) -> Void {
    if !this.ready || (this.issued && !rescue) { return; };
    let game = this.GetGameInstance();
    let p = GetPlayer(game);
    if !IsDefined(p) || !Equals(p, GetMainPlayer(game)) || p.IsReplacer() || p.IsDead() || !p.IsAttached() { return; };
    let defs = GetAllBlackboardDefs();
    let bb = p.GetPlayerStateMachineBlackboard();
    if !IsDefined(bb) || !IsDefined(EquipmentSystem.GetData(p)) { return; };
    if !rescue && (bb.GetInt(defs.PlayerStateMachine.SceneTier) != EnumInt(GameplayTier.Tier1_FullGameplay)
      || GameInstance.GetBlackboardSystem(game).Get(defs.UI_System).GetBool(defs.UI_System.IsInMenu)
      || GameInstance.GetWorkspotSystem(game).IsActorInWorkspot(p)) { return; };
    let id = t"Items.HannibalBD";
    if RPGManager.HasItem(p, id) || this.Worn(p) {
      this.issued = true;
      if rescue { UI.Show(UI.Text("Owned")); };
      return;
    };
    if IsDefined(TweakDBInterface.GetItemRecord(id)) && GameInstance.GetTransactionSystem(game).GiveItemByTDBID(p, id, 1) {
      this.issued = true;
      UI.Show(UI.Text("Granted"));
    } else {
      UI.Show(UI.Text("Missing"));
    };
  }

  // Require both a completed time wheel and a new housing Rested event.
  public final func PrepareSleep(data: ref<TimeSkipPopupData>) -> Void {
    this.sleeping = null;
    let token: wref<inkGameNotificationToken> = this.hubToken;
    if IsDefined(data) && IsDefined(token) && Equals(data.token, token) { return; };
    let p = GetPlayer(this.GetGameInstance());
    if this.unlocked || !IsDefined(p) || p.IsReplacer() || !this.Worn(p) { return; };
    this.sleeping = p;
    this.finished = false;
    this.rested = false;
    this.until = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance())) + 20.00;
    Settings.Log("sleep armed");
  }

  public final func SleepSignal(p: ref<PlayerPuppet>, isRested: Bool) -> Void {
    let owner: ref<PlayerPuppet> = this.sleeping;
    if !IsDefined(owner) || !Equals(owner, p) { return; };
    if EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance())) > this.until || !this.Worn(p) || p.IsDead() {
      this.sleeping = null;
      return;
    };
    if isRested {
      this.rested = true;
      Settings.Log("Rested");
    } else {
      this.finished = true;
      Settings.Log("time skip finished");
    };
    if this.finished && this.rested { this.Mode(true); };
  }

  public final func Start(npc: ref<NPCPuppet>) -> Void {
    if this.Busy() { return; };
    let p = GetPlayer(this.GetGameInstance());
    if !IsDefined(p) || (IsDefined(npc) && !Body.CanEat(p, npc)) { return; };
    this.run = new Meal();
    this.run.target = npc;
    this.run.preview = !IsDefined(npc);
    this.run.Begin(p);
    this.Refresh();
  }

  private final func OnPlayerDetach(request: ref<PlayerDetachRequest>) -> Void {
    this.Stop();
    this.focus = null;
    this.sleeping = null;
    this.hubToken = null;
    this.confirm = false;
  }

  private func OnDetach() -> Void {
    this.ready = false;
    this.Stop();
    if IsDefined(this.menuListener) {
      let def = GetAllBlackboardDefs().UI_System;
      let ui = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(def);
      if IsDefined(ui) { ui.UnregisterListenerBool(def.IsInMenu, this.menuListener); };
    };
  }
}

@wrapMethod(PlayerPuppet)
protected cb func OnSceneTierChange(newState: Int32) -> Bool {
  let result = wrappedMethod(newState);
  let state = State.Get();
  if IsDefined(state) && newState == EnumInt(GameplayTier.Tier1_FullGameplay) { state.TryIssue(false); };
  return result;
}

// Exclude both vanilla wait buttons, even if another mod grants Rested while waiting.
@wrapMethod(HubTimeSkipController)
protected cb func OnTimeSkipButtonPressed(e: ref<inkPointerEvent>) -> Bool {
  let result = wrappedMethod(e);
  let state = State.Get();
  if IsDefined(state) && IsDefined(this.m_timeSkipPopupToken) { state.hubToken = this.m_timeSkipPopupToken; };
  return result;
}

@wrapMethod(RadialHubTimeSkipController)
protected cb func OnTimeSkipButtonPressed(e: ref<inkPointerEvent>) -> Bool {
  let result = wrappedMethod(e);
  let state = State.Get();
  if IsDefined(state) && IsDefined(this.m_timeSkipPopupToken) { state.hubToken = this.m_timeSkipPopupToken; };
  return result;
}

@wrapMethod(TimeskipGameController)
private final func Apply() -> Void {
  let state = State.Get();
  if IsDefined(state) && this.m_inputEnabled && this.m_hoursToSkip > 0 { state.PrepareSleep(this.m_data); };
  wrappedMethod();
}

@wrapMethod(TimeskipGameController)
protected cb func OnCloseAfterFinishing(proxy: ref<inkAnimProxy>) -> Bool {
  let result = wrappedMethod(proxy);
  let state = State.Get();
  if IsDefined(state) && this.m_timeSkipped { state.SleepSignal(GetPlayer(GetGameInstance()), false); };
  return result;
}

@wrapMethod(PlayerPuppet)
protected cb func OnStatusEffectApplied(evt: ref<ApplyStatusEffectEvent>) -> Bool {
  let result = wrappedMethod(evt);
  if IsDefined(evt.staticData) && evt.staticData.GetID() == t"HousingStatusEffect.Rested" {
    let state = State.Get();
    if IsDefined(state) { state.SleepSignal(this, true); };
  };
  return result;
}
