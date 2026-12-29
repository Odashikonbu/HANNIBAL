module Hannibal.M1

enum Phase {
  Idle = 0,
  Starting = 1,
  Playing = 2,
  Cleaning = 3
}

// Each attempt has a different owner. An old callback cannot advance a new run.
class Cue extends DelayCallback {
  public let owner: wref<Presentation>;
  public let timeout: Bool;
  public let step: Int32;

  public func Call() -> Void {
    if IsDefined(this.owner) {
      this.owner.Advance(this.timeout, this.step);
    };
  }
}

public class Presentation extends IScriptable {
  protected func AcceptContext(hasChoices: Bool) -> Bool {
    return !hasChoices;
  }

  protected func Trace(message: String) -> Void {
    ModLog(n"HannibalM1", message);
  }

  protected func Ended(success: Bool) -> Void {}

  protected func Started(player: ref<PlayerPuppet>) -> Bool { return true; }

  private let phase: Phase;
  private let player: wref<PlayerPuppet>;
  private let psm: wref<IBlackboard>;
  private let ui: wref<IBlackboard>;
  private let photo: wref<IBlackboard>;
  private let timers: wref<DelaySystem>;
  private let locomotion: ref<CallbackHandle>;
  private let combat: ref<CallbackHandle>;
  private let tier: ref<CallbackHandle>;
  private let vitals: ref<CallbackHandle>;
  private let menu: ref<CallbackHandle>;
  private let photoMode: ref<CallbackHandle>;
  private let deadline: DelayID;
  private let pending: DelayID;
  private let splatter: ref<FxInstance>;
  private let tint: ref<inkRectangle>;
  private let tintFade: ref<inkAnimProxy>;

  public final func Active() -> Bool {
    return NotEquals(this.phase, Phase.Idle);
  }

  public final func Begin(player: ref<PlayerPuppet>) -> Void {
    if this.Active() || !IsDefined(player) {
      return;
    };
    let game = player.GetGame();
    let defs = GetAllBlackboardDefs();
    let bb = GameInstance.GetBlackboardSystem(game);
    if !IsDefined(bb) {
      return;
    };
    let state = defs.PlayerStateMachine;
    this.phase = Phase.Starting;
    this.player = player;
    this.psm = player.GetPlayerStateMachineBlackboard();
    this.ui = bb.Get(defs.UI_System);
    this.photo = bb.Get(defs.PhotoMode);
    this.timers = GameInstance.GetDelaySystem(game);
    this.deadline = GetInvalidDelayID();
    this.pending = GetInvalidDelayID();
    if !IsDefined(this.timers) || !this.Safe() {
      this.Stop("invalid context");
      return;
    };

    this.locomotion = this.psm.RegisterListenerInt(state.Locomotion, this, n"OnPosture");
    this.combat = this.psm.RegisterListenerInt(state.Combat, this, n"OnContext");
    this.tier = this.psm.RegisterListenerInt(state.SceneTier, this, n"OnContext");
    this.vitals = this.psm.RegisterListenerInt(state.Vitals, this, n"OnContext");
    this.menu = this.ui.RegisterListenerBool(defs.UI_System.IsInMenu, this, n"OnOverlay");
    this.photoMode = this.photo.RegisterListenerBool(defs.PhotoMode.IsActive, this, n"OnOverlay");
    if !IsDefined(this.locomotion) || !IsDefined(this.combat) || !IsDefined(this.tier)
      || !IsDefined(this.vitals) || !IsDefined(this.menu) || !IsDefined(this.photoMode) {
      this.Stop("listener failure");
      return;
    };
    this.deadline = this.After(5.00, 0, true);
    if this.deadline == GetInvalidDelayID() {
      this.Stop("arm timer failure");
      return;
    };
    this.Trace("armed");
    this.OnPosture(this.psm.GetInt(state.Locomotion));
  }

  private final func Safe() -> Bool {
    if !IsDefined(this.player) || !IsDefined(this.psm) || !IsDefined(this.ui) || !IsDefined(this.photo) {
      return false;
    };
    let game = this.player.GetGame();
    let defs = GetAllBlackboardDefs();
    let state = defs.PlayerStateMachine;
    let bb = GameInstance.GetBlackboardSystem(game);
    let spots = GameInstance.GetWorkspotSystem(game);
    let current: ref<PlayerPuppet> = this.player;
    if !IsDefined(bb) || !Equals(current, GetPlayer(game)) || !Equals(current, GetMainPlayer(game)) {
      return false;
    };
    let bd = bb.Get(defs.Braindance);
    let wheel = bb.Get(defs.UI_QuickSlotsData);
    let interactions = bb.Get(defs.UIInteractions);
    if !IsDefined(bd) || !IsDefined(wheel) || !IsDefined(interactions) {
      return false;
    };
    let hub = FromVariant<InteractionChoiceHubData>(interactions.GetVariant(defs.UIInteractions.InteractionChoiceHub));
    let dialogs = FromVariant<DialogChoiceHubs>(interactions.GetVariant(defs.UIInteractions.DialogChoiceHubs));
    return this.AcceptContext(hub.active && ArraySize(hub.choices) > 0) && ArraySize(dialogs.choiceHubs) == 0
      && !this.player.IsReplacer() && !this.player.IsDead() && !this.player.IsInCombat()
      && IsDefined(spots) && !spots.IsActorInWorkspot(this.player)
      && !this.ui.GetBool(defs.UI_System.IsInMenu) && !this.photo.GetBool(defs.PhotoMode.IsActive)
      && !bd.GetBool(defs.Braindance.IsActive) && !wheel.GetBool(defs.UI_QuickSlotsData.UIRadialContextRequest)
      && this.psm.GetInt(state.IsInWorkspot) == EnumInt(gamePSMWorkspotState.Default)
      && !this.psm.GetBool(state.IsInMinigame)
      && this.psm.GetInt(state.SceneTier) == EnumInt(GameplayTier.Tier1_FullGameplay)
      && this.psm.GetInt(state.Combat) != EnumInt(gamePSMCombat.InCombat)
      && this.psm.GetInt(state.Vitals) == EnumInt(gamePSMVitals.Alive)
      && this.psm.GetInt(state.Vehicle) == EnumInt(gamePSMVehicle.Default)
      && this.psm.GetInt(state.Takedown) == EnumInt(gamePSMTakedown.Default)
      && this.psm.GetInt(state.Swimming) == EnumInt(gamePSMSwimming.Default)
      && !this.psm.GetBool(state.MountedToVehicle) && !this.psm.GetBool(state.Carrying)
      && !this.psm.GetBool(state.IsInteractingWithDevice) && !this.psm.GetBool(state.IsInteractingViaPersonalLink)
      && !this.psm.GetBool(state.IsControllingDevice) && !this.psm.GetBool(state.IsControllingCamera)
      && !this.psm.GetBool(state.IsDoorInteractionActive) && !this.psm.GetBool(state.IsInLoreAnimationScene);
  }

  private cb func OnOverlay(open: Bool) -> Bool {
    if open {
      this.Stop("menu/photo");
    };
  }

  private cb func OnContext(value: Int32) -> Bool {
    if this.Active() && !this.Safe() {
      this.Stop("context changed");
    };
  }

  // Follow the player's own FPP crouch. Never force an exit or restore a pose.
  private cb func OnPosture(value: Int32) -> Bool {
    if Equals(this.phase, Phase.Starting) && value == EnumInt(gamePSMLocomotionStates.Default) {
      return false;
    };
    if value != EnumInt(gamePSMLocomotionStates.Crouch) {
      this.Stop("left crouch");
      return false;
    };
    if Equals(this.phase, Phase.Starting) {
      if !this.Safe() || !IsDefined(this.timers) {
        this.Stop("start rejected");
        return false;
      };
      this.timers.CancelCallback(this.deadline);
      this.phase = Phase.Playing;
      if !this.Started(this.player) {
        this.Stop("presentation controls unavailable");
        return false;
      };
      this.deadline = this.After(4.20, 1, true);
      this.pending = this.After(0.55, 1, false);
      if this.deadline == GetInvalidDelayID() || this.pending == GetInvalidDelayID() {
        this.Stop("play timer failure");
        return false;
      };
      this.Trace("playing");
    };
  }

  private final func After(seconds: Float, step: Int32, timeout: Bool) -> DelayID {
    let cue = new Cue();
    cue.owner = this;
    cue.step = step;
    cue.timeout = timeout;
    return this.timers.DelayCallback(cue, seconds, false);
  }

  public final func Advance(timeout: Bool, step: Int32) -> Void {
    if timeout {
      if (step == 0 && Equals(this.phase, Phase.Starting)) || (step == 1 && Equals(this.phase, Phase.Playing)) {
        this.deadline = GetInvalidDelayID();
        this.Stop("timeout");
      };
      return;
    };
    if NotEquals(this.phase, Phase.Playing) {
      return;
    };
    this.pending = GetInvalidDelayID();
    if !IsDefined(this.timers) || !this.Safe()
      || this.psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Locomotion) != EnumInt(gamePSMLocomotionStates.Crouch) {
      this.Stop("cue rejected");
      return;
    };
    if step == 4 {
      this.Stop("complete");
      return;
    };
    if step == 1 && !this.PlaySplatter() {
      this.Stop("camera splatter unavailable");
      return;
    };
    if step == 1 {
      this.FadeRed();
    };
    // Same one-shot as AudioSystem.PlayItemActionSound("Eat"), without an item action.
    let audio = GameInstance.GetAudioSystem(this.player.GetGame());
    if !IsDefined(audio) {
      this.Stop("audio unavailable");
      return;
    };
    audio.Play(n"ui_loot_eat");
    this.pending = this.After(1.00, step + 1, false);
    if this.pending == GetInvalidDelayID() {
      this.Stop("cue timer failure");
    };
  }

  private final func PlaySplatter() -> Bool {
    let game = this.player.GetGame();
    let fx = GameInstance.GetFxSystem(game);
    let camera = GameInstance.GetCameraSystem(game);
    let view: Transform;
    if !IsDefined(fx) || !IsDefined(camera) || !camera.GetActiveCameraWorldTransform(view) {
      return false;
    };
    let origin: WorldTransform;
    let resource: FxResource;
    resource.effect = ResourceAsyncRef.FromPath(r"base\\fx\\camera\\blood\\camera_blood_splatter.effect");
    WorldTransform.SetPosition(origin, Transform.GetPosition(view));
    WorldTransform.SetOrientation(origin, Transform.GetOrientation(view));
    this.splatter = fx.SpawnEffect(resource, origin, true);
    return IsDefined(this.splatter);
  }

  private final func FadeRed() -> Void {
    let ink = GameInstance.GetInkSystem();
    if !IsDefined(ink) {
      return;
    };
    let layer = ink.GetLayer(n"inkHUDLayer");
    if !IsDefined(layer) || !IsDefined(layer.GetVirtualWindow()) {
      return;
    };
    this.tint = new inkRectangle();
    this.tint.SetName(n"HannibalM1RedTint");
    this.tint.SetInteractive(false);
    this.tint.SetAnchor(inkEAnchor.Fill);
    this.tint.SetHAlign(inkEHorizontalAlign.Fill);
    this.tint.SetVAlign(inkEVerticalAlign.Fill);
    this.tint.SetTintColor(new HDRColor(0.55, 0.015, 0.025, 1.00));
    this.tint.SetOpacity(0.22);
    this.tint.Reparent(layer.GetVirtualWindow());
    let anim = new inkAnimDef();
    let alpha = new inkAnimTransparency();
    alpha.SetStartTransparency(0.22);
    alpha.SetEndTransparency(0.00);
    alpha.SetDuration(2.30);
    alpha.SetType(inkanimInterpolationType.Linear);
    alpha.SetMode(inkanimInterpolationMode.EasyIn);
    anim.AddInterpolator(alpha);
    this.tintFade = this.tint.PlayAnimation(anim);
    if !IsDefined(this.tintFade) {
      this.tint.SetVisible(false);
    };
  }

  public final func Stop(reason: String) -> Void {
    if !this.Active() || Equals(this.phase, Phase.Cleaning) {
      return;
    };
    this.phase = Phase.Cleaning;
    if IsDefined(this.timers) {
      if this.deadline != GetInvalidDelayID() { this.timers.CancelCallback(this.deadline); };
      if this.pending != GetInvalidDelayID() { this.timers.CancelCallback(this.pending); };
    };
    let defs = GetAllBlackboardDefs();
    let state = defs.PlayerStateMachine;
    if IsDefined(this.psm) {
      if IsDefined(this.locomotion) { this.psm.UnregisterListenerInt(state.Locomotion, this.locomotion); };
      if IsDefined(this.combat) { this.psm.UnregisterListenerInt(state.Combat, this.combat); };
      if IsDefined(this.tier) { this.psm.UnregisterListenerInt(state.SceneTier, this.tier); };
      if IsDefined(this.vitals) { this.psm.UnregisterListenerInt(state.Vitals, this.vitals); };
    };
    if IsDefined(this.ui) && IsDefined(this.menu) { this.ui.UnregisterListenerBool(defs.UI_System.IsInMenu, this.menu); };
    if IsDefined(this.photo) && IsDefined(this.photoMode) { this.photo.UnregisterListenerBool(defs.PhotoMode.IsActive, this.photoMode); };
    if IsDefined(this.splatter) {
      this.splatter.Kill();
      this.splatter = null;
    };
    if IsDefined(this.tintFade) {
      this.tintFade.Stop();
      this.tintFade = null;
    };
    if IsDefined(this.tint) {
      this.tint.SetVisible(false);
      let parent = this.tint.GetParentWidget() as inkCompoundWidget;
      if IsDefined(parent) {
        parent.RemoveChild(this.tint);
      };
      this.tint = null;
    };
    this.player = null;
    this.phase = Phase.Idle;
    this.Trace(reason);
    this.Ended(Equals(reason, "complete"));
  }
}
