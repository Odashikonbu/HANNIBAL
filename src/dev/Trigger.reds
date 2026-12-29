module Hannibal.M1

// Developer build only. Never consume or remap an input action.
public class HannibalPreviewSystem extends ScriptableSystem {
  private let key: ref<CallbackSystemHandler>;
  private let run: ref<Presentation>;

  private func OnAttach() -> Void {
    this.key = GameInstance.GetCallbackSystem().RegisterCallback(n"Input/Key", this, n"PreviewKey");
    if IsDefined(this.key) {
      this.key.AddTarget(InputTarget.Key(EInputKey.IK_Semicolon));
      ModLog(n"HannibalM1", "trigger registered");
    };
  }

  private cb func PreviewKey(evt: ref<KeyInputEvent>) -> Void {
    if NotEquals(evt.GetKey(), EInputKey.IK_Semicolon) || NotEquals(evt.GetAction(), EInputAction.IACT_Press) {
      return;
    };
    if IsDefined(this.run) && this.run.Active() {
      this.run.Stop("key cancel");
      return;
    };
    this.run = new Presentation();
    this.run.Begin(GetPlayer(this.GetGameInstance()));
  }

  private final func OnPlayerDetach(request: ref<PlayerDetachRequest>) -> Void {
    this.ResetPreview();
  }

  private func OnDetach() -> Void {
    if IsDefined(this.key) && this.key.IsRegistered() {
      this.key.Unregister();
    };
    this.key = null;
    this.ResetPreview();
  }

  private final func ResetPreview() -> Void {
    if IsDefined(this.run) {
      this.run.Stop("detach");
      this.run = null;
    };
  }
}
