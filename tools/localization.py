"""Build the Codeware packages and ArchiveXL onscreens from language files."""
import json

LOCALES = (
    "ar-ar", "cz-cz", "de-de", "en-us", "es-es", "es-mx", "fr-fr", "hu-hu",
    "it-it", "jp-jp", "kr-kr", "pl-pl", "pt-br", "ru-ru", "th-th", "tr-tr",
    "ua-ua", "zh-cn", "zh-tw",
)


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def generate_localization(project, output, keys, groups, stats, duration):
    source = project / "Localization"
    entries = [
        {"$type": "localizationPersistenceOnScreenEntry", "primaryKey": str(index),
         "secondaryKey": "Hannibal-" + key, "maleVariant": ""}
        for key, index in keys.items()
    ]
    template = {
        "Header": {"WolvenKitVersion": "10.0.0-beta.1", "WKitJsonVersion": "0.0.9",
                   "GameVersion": 2500, "DataType": "CR2W"},
        "Data": {"Version": 195, "BuildVersion": 0, "RootChunk": {
            "$type": "JsonResource", "cookingPlatform": "PLATFORM_PC",
            "root": {"HandleId": "0", "Data": {
                "$type": "localizationPersistenceOnScreenEntries", "entries": entries}}}},
    }
    english = read(source / "en-us.json")
    scripts = output / "Localization"
    scripts.mkdir(exist_ok=True)
    provider = [
        "module Hannibal", "import Codeware.Localization.*",
        "public class Languages extends ModLocalizationProvider {",
        '  public func GetFallback() -> CName = n"en-us"',
        "  public func GetPackage(language: CName) -> ref<ModLocalizationPackage> {",
        "    switch language {",
    ]
    xl = ["localization:", "  onscreens:"]
    for index, locale in enumerate(LOCALES):
        data = read(source / (locale + ".json"))
        ui = dict(data["ui"])
        if "assets" in data:
            assets = data["assets"]
        else:
            assets = {key: data[key] for key in ("Head", "BD")}
            assets["Devour"] = ui["Devour"]
            for name in ("Dark Future", "Flesh & Chrome"):
                key = "DF" if name == "Dark Future" else "FAC"
                ui[key] = name + " · " + data["Integration"]
                ui["No" + key] = name + " · " + data["NotDetected"]
            descriptions = {}
            for key, (_, value) in stats.items():
                label = data["stats"][key]
                bonus = f"+{round(value * 100)}%" if isinstance(value, float) else f"+{value}"
                descriptions[key] = f"{label} {bonus} ({duration} {data['Seconds']})"
                assets[key] = "HANNIBAL · " + label
                assets[key + "Desc"] = descriptions[key]
            for faction, proper_name, flesh, blood in groups:
                group = data.get(faction, proper_name)
                ui[faction] = group
                for kind, effect in (("Flesh", flesh), ("Blood", blood)):
                    key = faction + kind
                    assets[key] = data[kind].format(group=group)
                    assets[key + "Desc"] = data["Mode"] + " · " + descriptions[effect]
        assert set(ui) == set(english["ui"]), locale
        assert set(assets) == set(english["assets"]), locale
        assert all(isinstance(v, str) and v.strip() for v in (*ui.values(), *assets.values())), locale
        cls = "HannibalLocale" + str(index)
        body = ["module Hannibal", "import Codeware.Localization.*",
                f"public class {cls} extends ModLocalizationPackage {{",
                "  protected func DefineTexts() -> Void {"]
        for key, value in ui.items():
            body.append(f'    this.Text("Hannibal.{key}", {json.dumps(value, ensure_ascii=False)});')
        (scripts / (locale + ".reds")).write_text("\n".join(body + ["  }", "}"]) + "\n", encoding="utf-8")
        provider.append(f'      case n"{locale}": return new {cls}();')
        for entry in entries:
            entry["femaleVariant"] = assets[entry["secondaryKey"].removeprefix("Hannibal-")]
        resource = f"hannibal\\{locale}.json"
        template["Header"]["ArchiveFileName"] = resource
        (output / (locale + ".json.json")).write_text(json.dumps(template, ensure_ascii=False), encoding="utf-8")
        xl.append(f"    {locale}: {resource}")
    provider.extend(["    };", f'    return new HannibalLocale{LOCALES.index("en-us")}();', "  }", "}"])
    (scripts / "Languages.reds").write_text("\n".join(provider) + "\n", encoding="utf-8")
    (output / "Hannibal.archive.xl").write_text("\n".join(xl) + "\n", encoding="utf-8")
