module Hannibal

import RedscriptConfigFramework.*

public class Registration extends ScriptableService {
  private cb func OnLoad() -> Void {
    GameInstance.GetCallbackSystem().RegisterCallback(n"Session/Ready", this, n"OnReady");
  }

  private cb func OnReady(evt: ref<GameSessionEvent>) -> Void {
    if evt.IsPreGame() { return; };
    let game = GetGameInstance();
    let registry = DVRCF_Registry.Get(game);
    if IsDefined(registry) && !IsDefined(registry.GetEntry("HANNIBAL")) {
      DVRCF.Register(game, "HANNIBAL", "HANNIBAL", "", new Settings());
    };
    let state = State.Get();
    if IsDefined(state) { state.Ready(); };
  }
}

public class Settings extends DVRCF_Provider {
  private let logging: Bool;

  public static func Debug() -> Bool {
    let registry = DVRCF_Registry.Get(GetGameInstance());
    if !IsDefined(registry) { return false; };
    let entry = registry.GetEntry("HANNIBAL");
    return IsDefined(entry) && IsDefined(entry.provider) && entry.provider.GetBool("log");
  }

  public static func Log(message: String) -> Void {
    if Settings.Debug() { ModLog(n"Hannibal", message); };
  }

  public func GetBool(key: String) -> Bool {
    return Equals(key, "log") && this.logging;
  }

  public func SetBool(key: String, value: Bool) -> Void {
    if Equals(key, "log") { this.logging = value; };
  }

  public func RebuildAfter(key: String) -> Bool {
    return true;
  }

  public func BuildSchema() -> ref<DVRCF_Schema> {
    let state = State.Get();
    let b = DVRCF_SchemaBuilder.New("HANNIBAL").Tab("Hannibal.General");
    b.Label(IsDefined(state) && state.Enabled() ? "Hannibal.On" : "Hannibal.Off");
    b.Button("give", "Hannibal.Recover");
    if IsDefined(state) && state.confirm {
      b.Label("Hannibal.Question").Button("yes", "Hannibal.Yes").Button("no", "Hannibal.No");
    } else {
      b.Button("reset", "Hannibal.Normal");
    };
    b.Tab("Hannibal.Debug").Toggle("log", "Hannibal.Log")
      .Button("enable", "Hannibal.Enable").Button("disable", "Hannibal.Disable")
      .Button("preview", "Hannibal.Preview").Button("food", "Hannibal.Food")
      .Button("probe", "Hannibal.Probe").Button("clear", "Hannibal.Clear")
      .Label(Survival.DF() ? "Hannibal.DF" : "Hannibal.NoDF")
      .Label(Survival.FAC() ? "Hannibal.FAC" : "Hannibal.NoFAC");
    return b.Build();
  }

  public func OnButton(key: String) -> Void {
    let state = State.Get();
    let game = GetGameInstance();
    let p = GetPlayer(game);
    if !IsDefined(state) || !IsDefined(p) || p.IsReplacer() || p.IsDead() { return; };
    let confirmed = state.confirm;
    state.confirm = false;
    switch key {
      case "give": state.TryIssue(true); break;
      case "reset": state.confirm = state.Enabled(); break;
      case "yes": if confirmed { state.Mode(false); }; break;
      case "enable": state.Mode(true); break;
      case "disable": state.Mode(false); break;
      case "preview": state.debugPending = true; break;
      case "clear": state.Stop(); break;
      case "food":
        let tx = GameInstance.GetTransactionSystem(game);
        tx.GiveItemByTDBID(p, Catalog.Item("NCPD", false), 1);
        tx.GiveItemByTDBID(p, Catalog.Item("NCPD", true), 1);
        break;
      case "probe":
        let n = GameInstance.GetTargetingSystem(game).GetLookAtObject(p, true, true) as NPCPuppet;
        if !IsDefined(n) || !IsDefined(n.GetRecord()) {
          UI.Show(UI.Text("NoTarget"));
        } else {
          let allowed = !state.Busy() && Body.CanEat(p, n);
          UI.Show(UI.Text(Catalog.Group(n)) + UI.Text(allowed ? "Allowed" : "Denied"));
          if this.logging {
            ModLog(n"Hannibal", "target=" + Catalog.Group(n) + " dead=" + ToString(n.IsDeadNoStatPool())
              + " safe=" + ToString(Body.Eligible(n)) + " empty=" + ToString(n.HnbEmpty()) + " eligible=" + ToString(allowed));
          };
        };
        break;
    };
  }
}
