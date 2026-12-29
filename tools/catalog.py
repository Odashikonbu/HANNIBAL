"""Single source for loot, stat packages and ArchiveXL onscreens."""
from pathlib import Path
from localization import generate_localization

ROOT = Path(__file__).resolve().parents[1]
DURATION = 120
# affiliation, proper name, flesh, blood
groups = [
    ("Civilian","Civilian","Heal","Energy"),
    ("NCPD","NCPD","Armor","Recoil"),
    ("Maelstrom","Maelstrom","Armor","Chrome"),
    ("Animals","Animals","Melee","Stamina"),
    ("TygerClaws","Tyger Claws","Melee","Speed"),
    ("Valentinos","Valentinos","Health","Regen"),
    ("SixthStreet","6th Street","Crit","Recoil"),
    ("VoodooBoys","Voodoo Boys","RAM","Memory"),
    ("Scavengers","Scavengers","Med","Recharge"),
    ("TheMox","Mox","Economy","Speed"),
    ("Wraiths","Wraiths","Crit","Recovery"),
    ("Aldecaldos","Aldecaldos","Stamina","Recovery"),
    ("Arasaka","Arasaka","Pierce","Crit"),
    ("Militech","Militech","Armor","Mitigate"),
    ("Barghest","Barghest","Health","Recovery"),
    ("Other","Other faction","Heal","Energy"),
    ("Unknown","Unaffiliated","Heal","Energy"),
]
stats = {
    "Heal": ("HealthGeneralRegenRateMult",0.10),
    "Energy": ("StaminaRegenRateMult",0.10),
    "Armor": ("Armor",15),
    "Recoil": ("RecoilKickReduction",0.05),
    "Chrome": ("CyberwareCooldownReduction",0.05),
    "Melee": ("MeleeDamagePercentBonus",0.05),
    "Stamina": ("Stamina",5),
    "Speed": ("MaxSpeed",0.03),
    "Health": ("Health",10),
    "Regen": ("HealthOutOfCombatRegenRate",0.05),
    "Crit": ("CritChance",2),
    "RAM": ("Memory",1),
    "Memory": ("MemoryRegenRate",0.05),
    "Med": ("HealingItemsEffectPercentBonus",0.05),
    "Recharge": ("HealingItemsChargesRegenRate",0.05),
    "Economy": ("StaminaCostReduction",0.05),
    "Recovery": ("StaminaRegenRate",0.05),
    "Pierce": ("ArmorPenetrationBonus",0.05),
    "Mitigate": ("MitigationChance",2),
}
multipliers = {"Speed","Regen","Memory","Recharge","Recovery"}


def generate():
    root = ROOT / "build/m2data"
    root.mkdir(parents=True, exist_ok=True)
    texts = {}
    def loc(key):
        idx = 8372194600000000000 + len(texts)
        texts[key] = idx
        return f'LocKey#{idx}'
    title = loc("Head")
    desc = loc("BD")
    verb = loc("Devour")
    output = [f"""Items.HannibalBD:
  $base: Items.Tech_02_basic_01
  tags: [Clothing, FaceArmor]
  displayName: {title}
  localizedDescription: {desc}
  localizedName: ''
Interactions.HannibalDevour:
  $base: Interactions.Use
  name: HannibalDevour
  caption: {verb}
Hannibal.DevourMovementLock:

  $base: GameplayRestriction.NoMovement

  duration: Hannibal.DevourMovementDuration

Hannibal.DevourMovementDuration:

  $base: Items.WellFedDuration

  statModifiers:

    - $base: Items.WellFedDuration_inline0

      value: 6

Hannibal.Duration:
  $base: Items.WellFedDuration
  statModifiers:
    - $base: Items.WellFedDuration_inline0
      value: {DURATION}
"""]
    for key, (stat, value) in stats.items():
        name = loc(key)
        info = loc(key + "Desc")
        modifier = "AdditiveMultiplier" if key in multipliers else "Additive"
        output.append(f"""Hannibal.{key}:
  $base: BaseStatusEffect.WellFed
  duration: Hannibal.Duration
  uiData:
    $base: BaseStatusEffect.WellFed_inline4
    displayName: "{name}"
    description: "{info}"
  packages:
    - $base: BaseStatusEffect.WellFed_inline0
      stats:
        - $base: BaseStatusEffect.WellFed_inline1
          modifierType: {modifier}
          statType: BaseStats.{stat}
          value: {value}
""")
    for faction, _, flesh, blood in groups:
        for kind in ("Flesh", "Blood"):
            meat = kind == "Flesh"
            base = "LowQualityFood1" if meat else "GoodQualityDrink11"
            key = faction+kind
            name = loc(key)
            info = loc(key+"Desc")
            tags = ["FACMeal","FACCommon","DarkFutureConsumableNutrition","DarkFutureConsumableNutritionTier3"] if meat else ["FACDrink","FACCommon","DarkFutureConsumableHydration","DarkFutureConsumableHydrationTier2"]
            tags += ["Preload", "Consumable", "Edible", "HasModel"]
            tags += ["Food", "Low"] if meat else ["Drink"]
            appearance = "LowQualityFood1_Eezy_Beef" if meat else "GoodQualityDrink11_Tomato_Juice"
            output.append(f"""Items.Hannibal{key}:
  $base: Items.{base}
  appearanceName: {appearance}
  displayName: {name}
  localizedDescription: {info}
  localizedName: ''
  tags: [{", ".join(tags)}]
""")
    (root/"Hannibal.yaml").write_text(''.join(output),encoding="utf8")
    code = ['module Hannibal\n\npublic abstract class Catalog {',
            f'  public static func DevourKey() -> String = "{verb}"',
            '  public static func Group(npc: ref<NPCPuppet>) -> String {',
            '    let faction = npc.GetRecord().Affiliation();',
            '    if npc.IsCharacterPolice() { return "NCPD"; };',
            '    if IsDefined(faction) {','      switch faction.Type() {']
    for group, *_ in groups[:-2]:
        code.append(f'        case gamedataAffiliation.{group}: return "{group}";')
    code += ['        case gamedataAffiliation.Wraiths_Former: return "Wraiths";',
             '        case gamedataAffiliation.Unknown:', '        case gamedataAffiliation.Unaffiliated:',
             '        case gamedataAffiliation.Invalid: break;', '        default: return "Other";','      };','    };',
             '    return npc.IsCharacterCivilian() ? "Civilian" : "Unknown";','  }',
             '  public static func Item(group: String, blood: Bool) -> TweakDBID {',
             '    return TDBID.Create("Items.Hannibal" + group + (blood ? "Blood" : "Flesh"));','  }',
             '  public static func Effect(id: TweakDBID) -> CName {']
    for group, _, flesh, blood in groups:
        for kind,eff in [("Flesh",flesh),("Blood",blood)]:
            code.append(f'    if id == t"Items.Hannibal{group}{kind}" {{ return n"{eff}"; }};')
    code += ['    return n"None";','  }','  public static func Clear(p: ref<PlayerPuppet>) -> Void {']
    for key in stats:
        code.append(f'    StatusEffectHelper.RemoveStatusEffect(p, t"Hannibal.{key}");')
    (root/"Catalog.reds").write_text('\n'.join(code+['  }','}'])+'\n',encoding='utf8')
    generate_localization(ROOT, root, texts, groups, stats, DURATION)


if __name__ == "__main__":
    generate()
