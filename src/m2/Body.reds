module Hannibal

import Hannibal.M1.Presentation

@addField(ScriptedPuppetPS)
public persistent let hnbLootAttempted: Bool;

@addField(ScriptedPuppetPS)
public persistent let hnbConsumed: Bool;

@addField(ScriptedPuppetPS)
private persistent let hnbFleshGranted: Bool;

@addField(ScriptedPuppetPS)
private persistent let hnbBloodGranted: Bool;

public class HnbLootCheck extends Event {
  public let retries: Int32;
}

@addField(NPCPuppet)
private let hnbLootCheck: ref<HnbLootCheck>;

@addMethod(ScriptedPuppet)
public final func HnbEmpty() -> Bool {
  return IsDefined(this.m_inventoryComponent) && this.m_inventoryComponent.IsAccessible()
    && !gamePuppet.HasLootableItems(this);
}

public abstract class Body {
  public static func Eligible(n: ref<NPCPuppet>) -> Bool {
    if !IsDefined(n) || !n.IsAttached() || !IsDefined(n.GetPuppetPS()) || !n.IsDeadNoStatPool() || !n.IsDead() {
      return false;
    };
    let record = n.GetRecord();
    if !IsDefined(record) || !IsDefined(record.CharacterType()) {
      return false;
    };
    // Generic records can explicitly have a null .quest. Fail closed on broken references.
    let quest = record.Quest();
    if IsDefined(quest) {
      if NotEquals(quest.Type(), gamedataNPCQuestAffiliation.General) { return false; };
    } else {
      if TDBID.IsValid(TweakDBInterface.GetForeignKey(record.GetID() + t".quest", record.GetID())) { return false; };
    };
    return n.IsHuman() && !record.IsChild() && !n.IsQuest() && !n.IsBoss() && !n.IsVendor()
      && !n.IsPlayerCompanion()
      && !GameInstance.GetSceneSystem(n.GetGame()).GetScriptInterface().IsEntityInScene(n.GetEntityID());
  }

  public static func CanEat(p: ref<PlayerPuppet>, n: ref<NPCPuppet>, opt committedTarget: Bool) -> Bool {
    let state = State.Get();
    if !IsDefined(state) || !state.Enabled() || !IsDefined(p) || p.IsDead() || p.IsReplacer() || p.IsInCombat()
      || !Body.Eligible(n) || n.GetPuppetPS().hnbConsumed || !n.HnbEmpty() {
      return false;
    };
    let game = p.GetGame();
    let bb = p.GetPlayerStateMachineBlackboard();
    let def = GetAllBlackboardDefs().PlayerStateMachine;
    if !IsDefined(bb) || bb.GetInt(def.Locomotion) != EnumInt(gamePSMLocomotionStates.Crouch)
      || bb.GetInt(def.SceneTier) != EnumInt(GameplayTier.Tier1_FullGameplay)
      || bb.GetBool(def.Carrying) || bb.GetBool(def.CarryingDisposal) || bb.GetBool(def.MountedToVehicle)
      || bb.GetBool(def.IsInteractingWithDevice) || bb.GetBool(def.IsInteractingViaPersonalLink)
      || bb.GetBool(def.IsControllingDevice) || bb.GetBool(def.IsControllingCamera)
      || bb.GetBool(def.IsDoorInteractionActive) || bb.GetBool(def.IsInLoreAnimationScene) || bb.GetBool(def.IsInMinigame)
      || bb.GetInt(def.Takedown) != EnumInt(gamePSMTakedown.Default)
      || GameInstance.GetMountingFacility(game).IsMountedToAnything(n.GetEntityID())
      || GameInstance.GetWorkspotSystem(game).IsActorInWorkspot(p)
      || Vector4.Distance(p.GetWorldPosition(), n.GetWorldPosition()) > 2.50 {
      return false;
    };
    let ui = GetAllBlackboardDefs().UIInteractions;
    let board = GameInstance.GetBlackboardSystem(game).Get(ui);
    if !IsDefined(board) || ArraySize(FromVariant<DialogChoiceHubs>(board.GetVariant(ui.DialogChoiceHubs)).choiceHubs) > 0 {
      return false;
    };
    if committedTarget { return true; };
    let looked = GameInstance.GetTargetingSystem(game).GetLookAtObject(p, true, true) as NPCPuppet;
    return Equals(looked, n);
  }

  public static func AddFood(n: ref<NPCPuppet>) -> Bool {
    let state = State.Get();
    if !IsDefined(state) || !state.Enabled() || !IsDefined(n) { return true; };
    if !Body.Eligible(n) { return false; };
    let ps = n.GetPuppetPS();
    if ps.hnbLootAttempted || ps.hnbConsumed { return true; };
    let group = Catalog.Group(n);
    let flesh = Catalog.Item(group, false);
    let blood = Catalog.Item(group, true);
    let tx = GameInstance.GetTransactionSystem(n.GetGame());
    if !IsDefined(tx) || !IsDefined(TweakDBInterface.GetItemRecord(flesh)) || !IsDefined(TweakDBInterface.GetItemRecord(blood)) {
      Settings.Log("food records unavailable");
      return false;
    };
    if !ps.hnbFleshGranted {
      ps.hnbFleshGranted = RPGManager.HasItem(n, flesh) || tx.GiveItemByTDBID(n, flesh, 1);
    };
    if !ps.hnbBloodGranted {
      ps.hnbBloodGranted = RPGManager.HasItem(n, blood) || tx.GiveItemByTDBID(n, blood, 1);
    };
    ps.hnbLootAttempted = ps.hnbFleshGranted && ps.hnbBloodGranted;
    n.EvaluateLootQualityEvent();
    if Settings.Debug() {
      ModLog(n"Hannibal", "loot " + group + " flesh=" + ToString(ps.hnbFleshGranted) + " blood=" + ToString(ps.hnbBloodGranted));
    };
    return ps.hnbLootAttempted;
  }
}

@wrapMethod(ScriptedPuppet)
protected func OnDied() -> Void {
  wrappedMethod();
  let state = State.Get();
  let npc = this as NPCPuppet;
  if IsDefined(state) && state.Enabled() && IsDefined(npc) {
    npc.HnbScheduleLoot(11);
  };
}

@addMethod(NPCPuppet)
public final func HnbScheduleLoot(retries: Int32) -> Void {
  let check = new HnbLootCheck();
  check.retries = retries;
  this.hnbLootCheck = check;
  GameInstance.GetDelaySystem(this.GetGame()).DelayEvent(this, check, 0.25);
}

@addMethod(NPCPuppet)
protected cb func OnHnbLootCheck(check: ref<HnbLootCheck>) -> Bool {
  if !Equals(check, this.hnbLootCheck) { return false; };
  this.hnbLootCheck = null;
  if !this.IsAttached() || !this.IsDeadNoStatPool() { return false; };
  if Body.AddFood(this) { return true; };
  if check.retries > 0 {
    this.HnbScheduleLoot(check.retries - 1);
  } else {
    if Settings.Debug() {
      let record = this.GetRecord();
      let affiliation = "none";
      if IsDefined(record) && IsDefined(record.Quest()) { affiliation = ToString(record.Quest().Type()); };
      ModLog(n"Hannibal", "loot skipped record=" + TDBID.ToStringDEBUG(this.GetRecordID())
        + " healthDead=" + ToString(this.IsDead()) + " quest=" + ToString(this.IsQuest())
        + " questAffiliation=" + affiliation
        + " defeated=" + ToString(ScriptedPuppet.IsDefeated(this))
        + " unconscious=" + ToString(ScriptedPuppet.IsUnconscious(this)));
    };
  };
  return false;
}

@addField(NPCPuppet)
private let hnbHidden: Bool;

@addMethod(NPCPuppet)
public final func HnbConceal() -> Void {
  this.hnbHidden = true;
  for component in this.GetComponents() {
    let visual = component as IVisualComponent;
    if IsDefined(visual) {
      visual.TemporaryHide(true);
    };
  };
  this.SetDisableRagdoll(true);
  this.DisableCollision();
  if IsDefined(this.m_interactionComponent) {
    this.m_interactionComponent.Toggle(false);
  };
}

@wrapMethod(NPCPuppet)
protected cb func OnRagdollDisabledEvent(evt: ref<RagdollNotifyDisabledEvent>) -> Bool {
  let result = wrappedMethod(evt);
  if this.hnbHidden && this.IsDeadNoStatPool() { this.DisableCollision(); };
  return result;
}

@wrapMethod(NPCPuppet)
protected cb func OnGameAttached() -> Bool {
  let result = wrappedMethod();
  let ps = this.GetPuppetPS();
  if IsDefined(ps) && (ps.hnbConsumed || ps.hnbLootAttempted || ps.hnbFleshGranted || ps.hnbBloodGranted) {
    if !this.IsDeadNoStatPool() {
      ps.hnbConsumed = false;
      ps.hnbLootAttempted = false;
      ps.hnbFleshGranted = false;
      ps.hnbBloodGranted = false;
    } else {
      if ps.hnbConsumed && Body.Eligible(this) && this.HnbEmpty() {
        this.HnbConceal();
      };
    };
  };
  return result;
}

@wrapMethod(NPCPuppet)
protected func OnResurrected() -> Void {
  this.hnbLootCheck = null;
  let ps = this.GetPuppetPS();
  if IsDefined(ps) {
    if this.hnbHidden {
      this.hnbHidden = false;
      this.SetDisableRagdoll(false);
      for component in this.GetComponents() {
        let visual = component as IVisualComponent;
        if IsDefined(visual) { visual.TemporaryHide(false); };
      };
      if IsDefined(this.m_interactionComponent) { this.m_interactionComponent.Toggle(true); };
    };
    ps.hnbConsumed = false;
    ps.hnbLootAttempted = false;
    ps.hnbFleshGranted = false;
    ps.hnbBloodGranted = false;
  };
  wrappedMethod();
}

@wrapMethod(ScriptedPuppetPS)
private final func PushChoicesToInteractionComponent(interactionComponent: ref<InteractionComponent>, const context: script_ref<GetActionsContext>, choices: script_ref<[InteractionChoice]>) -> Void {
  if Equals(Deref(context).interactionLayerTag, n"Loot") && Equals(Deref(context).requestType, gamedeviceRequestType.Direct)
    && !this.GetHudManager().IsQuickHackPanelOpened() {
    let state = State.Get();
    if IsDefined(state) && state.Enabled() && !state.Busy() && ArraySize(Deref(choices)) < 4 {
      let npc = this.GetOwnerEntity() as NPCPuppet;
      let p = GetPlayer(this.GetGameInstance());
      if Body.CanEat(p, npc) {
        let free = true;
        for existing in Deref(choices) {
          let data = InteractionChoiceMetaData.GetTweakData(existing.choiceMetaData);
          if !IsDefined(data) || NotEquals(data.Name(), "PickUpBody") { free = false; };
        };
        if free {
          let choice: InteractionChoice;
          choice.choiceMetaData.tweakDBID = t"Interactions.HannibalDevour";
          choice.choiceMetaData.tweakDBName = "HannibalDevour";
          choice.caption = Catalog.DevourKey();
          ArrayPush(Deref(choices), choice);
          this.SetHasDirectInteractionChoicesActive(true);
        };
      };
    };
  };
  wrappedMethod(interactionComponent, context, choices);
}

@wrapMethod(ScriptedPuppet)
protected cb func OnInteractionActivated(evt: ref<InteractionActivationEvent>) -> Bool {
  let result = wrappedMethod(evt);
  if Equals(evt.layerData.tag, n"Loot") && IsDefined(evt.activator as PlayerPuppet) {
    let npc = this as NPCPuppet;
    if IsDefined(npc) {
      this.hnbLootLayerActive = Equals(evt.eventType, gameinteractionsEInteractionEventType.EIET_activate);
      let state = State.Get();
      if this.hnbLootLayerActive && IsDefined(state) && state.Enabled() {
        this.QueueEvent(new HnbRefreshLootChoices());
        state.Refresh();
      };
    };
  };
  return result;
}

@wrapMethod(ScriptedPuppet)
protected cb func OnInventoryEmptyEvent(evt: ref<OnInventoryEmptyEvent>) -> Bool {
  let result = wrappedMethod(evt);
  let state = State.Get();
  if this.hnbLootLayerActive && IsDefined(state) && state.Enabled() {
    this.QueueEvent(new HnbRefreshLootChoices());
  };
  return result;
}

public class HnbRefreshLootChoices extends Event {}

@addField(ScriptedPuppet)
private let hnbLootLayerActive: Bool;

@addMethod(ScriptedPuppet)
protected cb func OnHnbRefreshLootChoices(evt: ref<HnbRefreshLootChoices>) -> Bool {
  let state = State.Get();
  let npc = this as NPCPuppet;
  if !IsDefined(state) || !IsDefined(npc) || !this.IsAttached() || !this.hnbLootLayerActive
    || npc.GetPuppetPS().hnbConsumed
    || !IsDefined(this.m_interactionComponent) || !IsDefined(this.m_objectActionsCallbackCtrl)
    || !this.GetPS().HasActiveContext(gamedeviceRequestType.Direct) { return false; };
  let context: GetActionsContext;
  context.requestorID = this.GetEntityID();
  context.requestType = gamedeviceRequestType.Direct;
  context.processInitiatorObject = GetPlayer(this.GetGame());
  context.interactionLayerTag = n"Loot";
  this.GetPS().DetermineInteractionState(this.m_interactionComponent, context, this.m_objectActionsCallbackCtrl);
  return true;
}

@wrapMethod(PlayerPuppet)
protected cb func OnLocomotionStateChanged(newState: Int32) -> Bool {
  let result = wrappedMethod(newState);
  let state = State.Get();
  if IsDefined(state) {
    if newState == EnumInt(gamePSMLocomotionStates.Default) { state.TryIssue(false); };
    if state.Enabled() { state.Refresh(); };
  };
  return result;
}

@wrapMethod(PlayerPuppet)
protected cb func OnCombatStateChanged(newState: Int32) -> Bool {
  let result = wrappedMethod(newState);
  let state = State.Get();
  if IsDefined(state) && state.Enabled() { state.Refresh(); };
  return result;
}

@wrapMethod(PlayerPuppet)
protected cb func OnCurrentVisibleTargetChanged(targetId: EntityID) -> Bool {
  let result = wrappedMethod(targetId);
  let state = State.Get();
  if IsDefined(state) && state.Enabled() {
    state.Refresh();
  };
  return result;
}

@wrapMethod(ScriptedPuppet)
protected cb func OnInteractionUsed(evt: ref<InteractionChoiceEvent>) -> Bool {
  if evt.choice.choiceMetaData.tweakDBID == t"Interactions.HannibalDevour" {
    let state = State.Get();
    let n = this as NPCPuppet;
    if IsDefined(state) && IsDefined(n) && IsDefined(evt.activator as PlayerPuppet) {
      state.Start(n);
    };
    return true;
  };
  return wrappedMethod(evt);
}

public class Meal extends Presentation {
  public let target: wref<NPCPuppet>;
  public let preview: Bool;
  private let controlledPlayer: wref<PlayerPuppet>;
  private let camera: wref<FPPCameraComponent>;
  private let originalZoom: Float;
  private let appliedZoom: Float;

  protected func Trace(message: String) -> Void {
    Settings.Log(message);
  }

  protected func AcceptContext(hasChoices: Bool) -> Bool {
    if this.preview { return !hasChoices; };
    return Body.CanEat(GetPlayer(GetGameInstance()), this.target, IsDefined(this.controlledPlayer));
  }

  protected func Started(player: ref<PlayerPuppet>) -> Bool {
    if this.preview { return true; };
    let corpse: ref<NPCPuppet> = this.target;
    let camera = player.GetFPPCameraComponent();
    let targeting = GameInstance.GetTargetingSystem(player.GetGame());
    if !IsDefined(corpse) || !IsDefined(camera) || !IsDefined(targeting)
      || !StatusEffectHelper.ApplyStatusEffect(player, t"Hannibal.DevourMovementLock") {
      return false;
    };
    this.controlledPlayer = player;
    this.camera = camera;
    this.originalZoom = camera.GetZoom();
    this.appliedZoom = MaxF(this.originalZoom, 1.35);
    camera.SetZoom(this.appliedZoom);
    let aim: AimRequest;
    aim.duration = 0.25;
    aim.maxDuration = 4.20;
    aim.adjustPitch = true;
    aim.adjustYaw = true;
    aim.easeIn = true;
    aim.easeOut = true;
    aim.precision = 0.01;
    aim.processAsInput = true;
    aim.endOnTimeExceeded = true;
    aim.lookAtTarget = corpse.GetWorldPosition() + new Vector4(0.00, 0.00, 0.25, 0.00);
    targeting.LookAt(player, aim);
    return true;
  }

  protected func Ended(success: Bool) -> Void {
    let state = State.Get();
    let p = GetPlayer(GetGameInstance());
    let n: ref<NPCPuppet> = this.target;
    this.target = null;
    let controlled: ref<PlayerPuppet> = this.controlledPlayer;
    if IsDefined(controlled) {
      GameInstance.GetTargetingSystem(controlled.GetGame()).BreakLookAt(controlled);
      if IsDefined(this.camera) && AbsF(this.camera.GetZoom() - this.appliedZoom) < 0.01 {
        this.camera.SetZoom(this.originalZoom);
      };
      StatusEffectHelper.RemoveStatusEffect(controlled, t"Hannibal.DevourMovementLock");
    };
    this.controlledPlayer = null;
    this.camera = null;
    if !IsDefined(state) || !Equals(state.run, this) { return; };
    if success && !this.preview && Body.CanEat(p, n, true) {
      let group = Catalog.Group(n);
      n.GetPuppetPS().hnbConsumed = true;
      n.HnbConceal();
      Benefits.Restore(p, gamedataStatPoolType.Health, 15.00);
      Benefits.Consume(p, Catalog.Item(group, false));
      Benefits.Consume(p, Catalog.Item(group, true));
      Survival.Feed(p, group);
      Settings.Log("committed");
    };
    state.Refresh();
  }
}
