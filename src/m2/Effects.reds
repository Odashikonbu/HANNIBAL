module Hannibal

@if(ModuleExists("DarkFuture.Main"))
import DarkFuture.Main.DFMainSystem
@if(ModuleExists("FleshAndChrome"))
import FleshAndChrome.*

public abstract class Benefits {
  public static func Restore(p: ref<PlayerPuppet>, pool: gamedataStatPoolType, amount: Float) -> Void {
    GameInstance.GetStatPoolsSystem(p.GetGame()).RequestChangingStatPoolValue(Cast<StatsObjectID>(p.GetEntityID()), pool, amount, p, false, true);
  }

  public static func Consume(p: ref<PlayerPuppet>, id: TweakDBID) -> Void {
    let effect = Catalog.Effect(id);
    switch effect {
      case n"None": return;
    };
    let buff = TDBID.Create("Hannibal." + NameToString(effect));
    if IsDefined(TweakDBInterface.GetStatusEffectRecord(buff)) {
      StatusEffectHelper.ApplyStatusEffect(p, buff);
    };
  }
}

@wrapMethod(ConsumeAction)
public func CompleteAction(gameInstance: GameInstance) -> Void {
  let p: ref<PlayerPuppet> = this.GetExecutor() as PlayerPuppet;
  let data = this.GetItemData();
  let id: TweakDBID;
  if IsDefined(p) && IsDefined(data) { id = ItemID.GetTDBID(data.GetID()); };
  wrappedMethod(gameInstance);
  if IsDefined(p) && Equals(p, GetPlayer(gameInstance)) && TDBID.IsValid(id) {
    let state = State.Get();
    if IsDefined(state) && state.Enabled() { Benefits.Consume(p, id); };
  };
}

public abstract class Survival {
  public static func Feed(p: ref<PlayerPuppet>, group: String) -> Void {
    Survival.DarkFutureMeal(group);
    Survival.ChromeMeal(p);
  }

  @if(ModuleExists("DarkFuture.Main"))
  private static func DarkFutureMeal(group: String) -> Void {
    let system = DFMainSystem.Get();
    if IsDefined(system) {
      let food = TweakDBInterface.GetItemRecord(Catalog.Item(group, false));
      let drink = TweakDBInterface.GetItemRecord(Catalog.Item(group, true));
      if IsDefined(food) && IsDefined(drink) {
        system.DispatchItemConsumedEvent(food, false, true);
        system.DispatchItemConsumedEvent(drink, false, true);
      };
    };
  }

  @if(!ModuleExists("DarkFuture.Main"))
  private static func DarkFutureMeal(group: String) -> Void {}

  @if(ModuleExists("FleshAndChrome"))
  private static func ChromeMeal(p: ref<PlayerPuppet>) -> Void {
    let system = GameInstance.GetScriptableSystemsContainer(p.GetGame()).Get(n"FleshAndChrome.FACSystem") as FACSystem;
    if IsDefined(system) && system.IsEnabled() {
      system.QueueConsume(p, FACConsumeKind.Meal(), 0.50);
      system.QueueConsume(p, FACConsumeKind.Drink(), 0.50);
    };
  }

  @if(!ModuleExists("FleshAndChrome"))
  private static func ChromeMeal(p: ref<PlayerPuppet>) -> Void {}

  @if(ModuleExists("DarkFuture.Main"))
  public static func DF() -> Bool = true
  @if(!ModuleExists("DarkFuture.Main"))
  public static func DF() -> Bool = false
  @if(ModuleExists("FleshAndChrome"))
  public static func FAC() -> Bool = true
  @if(!ModuleExists("FleshAndChrome"))
  public static func FAC() -> Bool = false
}
