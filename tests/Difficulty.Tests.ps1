$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$data = Join-Path $root 'Base.SC2Data\GameData'
function Assert($condition, [string]$message) {
    if (!$condition) { throw $message }
}
function Catalog($name) {
    $doc = [Xml.XmlDocument]::new()
    $doc.Load((Join-Path $data "$name.xml"))
    return ,$doc
}
$unit = Catalog UnitData
$actor = Catalog ActorData
$model = Catalog ModelData
$button = Catalog ButtonData
$ability = Catalog AbilData
$weapon = Catalog WeaponData
$effect = Catalog EffectData
$debug = $unit.SelectSingleNode('/Catalog/CUnit[@id="EscapeDebugSpore"]')
$entries = $debug.SelectNodes('CardLayouts[@CardId]/LayoutButtons[@Type="AbilCmd"]')
Assert ($entries.Count -eq 20) 'Expected 20 monster spawn commands'
foreach ($card in $debug.SelectNodes('CardLayouts')) {
    $positions = @($card.SelectNodes('LayoutButtons') | ForEach-Object { "$($_.Row),$($_.Column)" })
    Assert ($positions.Count -eq ($positions | Sort-Object -Unique).Count) 'Overlapping debug buttons'
    if ($card.HasAttribute('CardId')) {
        Assert ($card.GetAttribute('CardId') -match '^[0-9]{4}$') 'Expected a four-character numeric card ID'
        Assert ($card.SelectSingleNode('LayoutButtons[@Type="CancelSubmenu"]')) 'Missing return button'
    }
}
foreach ($i in 1..20) {
    $id = "EscapeMonster$i"
    $command = "EscapeSpawn$i"
    Assert ($entries | Where-Object AbilCmd -eq "$command,Execute") "Missing menu slot for $id"
    Assert ($debug.SelectSingleNode("AbilArray[@Link='$command']")) "Missing debug ability $command"
    Assert ($ability.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='$command']/CmdButtonArray[@DefaultButtonFace='$command']")) "Broken command $command"
    Assert ($button.SelectSingleNode("/Catalog/CButton[@id='$command']/Icon")) "Missing icon $command"
    Assert ($unit.SelectSingleNode("/Catalog/CUnit[@id='$id']/WeaponArray[@Link='${id}Attack']")) "Monster weapon missing for $id"
    $visual = $actor.SelectSingleNode("/Catalog/CActorUnit[@id='$id' and @unitName='$id']")
    Assert ($visual.Model.value -eq "${id}Model" -and
        $model.SelectSingleNode("/Catalog/CModel[@id='${id}Model']/Model[contains(@value,'.m3')]")) "Explicit monster mesh missing for $id"
    Assert ($actor.SelectSingleNode("/Catalog/CActorAction[@effectAttack='${id}AttackDamage']/ImpactMap[@Sound]")) "No combat sound for $id"
    Assert ($button.SelectSingleNode("/Catalog/CButton[@id='$command']/Icon").value -eq $visual.UnitIcon.value) "Monster icon mismatch for $id"
    Assert ($unit.SelectSingleNode("/Catalog/CUnit[@id='$id']/ShieldRegenRate[@value='0']")) "Monster shields should not regenerate: $id"
    Assert ($unit.SelectSingleNode("/Catalog/CUnit[@id='$id']/BehaviorArray[@Link='EscapeMonsterUsesNaturalShield']")) "Monster shield VFX exception missing: $id"
    Assert ($weapon.SelectSingleNode("/Catalog/CWeaponLegacy[@id='${id}Attack']")) "No matching weapon for $id"
    Assert ($effect.SelectSingleNode("/Catalog/CEffectDamage[@id='${id}AttackDamage']/Amount")) "Difficulty damage link missing for $id"
}
Assert ($unit.SelectSingleNode('/Catalog/CUnit[@id="EscapeMonster1"]/LifeMax').value -eq '50') 'Zergling must use the design base HP'
Assert ($unit.SelectSingleNode('/Catalog/CUnit[@id="EscapeMonster20"]/ShieldsMax').value -eq '13500') 'Queen shield must be 150% of base HP'
Assert ($effect.SelectSingleNode('/Catalog/CEffectDamage[@id="EscapeMonster2AttackDamage"]/AttributeBonus[@index="Light"]').value -eq '20') 'Infested marine light bonus is missing'
Assert ($effect.SelectSingleNode('/Catalog/CEffectDamage[@id="EscapeMonster3AttackDamage"]/AttributeBonus[@index="Structure"]').value -eq '50') 'Baneling structure bonus is missing'
$source = Get-Content -LiteralPath (Join-Path $root 'Difficulty.galaxy') -Raw
$triggers = [Xml.XmlDocument]::new()
$triggers.Load((Join-Path $root 'Triggers'))
Assert ($triggers.SelectSingleNode('//*[@Id="ED200003"]/InitFunc').InnerText -eq 'EscapeDifficulty_Init') 'Editor trigger source is not wired'
$generated = Get-Content -LiteralPath (Join-Path $root 'MapScript.galaxy') -Raw
Assert ($generated.Contains('include "Difficulty"') -and $generated.Contains('EscapeDifficulty_Init();')) 'Missing generated entry point'
Assert ([regex]::Matches($source, '\bUnitCreate\(').Count -eq 1) 'Spawning must use one manual path'

# Execute the actual vote and spawn functions with deterministic engine doubles.
$converted = $source.Replace("`r`n", "`n") -replace '(?m)^int\[7\] (\w+);', 'static int[] $1 = new int[7];' `
    -replace '(?m)^(\w+) (gv_\w+|gt_\w+)(.*);$', 'static $1 $2$3;' `
    -replace '\bint\[4\] counts;', 'int[] counts = new int[4];' `
    -replace '\bfixed\b', 'double' -replace '\btext\b', 'string' `
    -replace '(?m)^(\w+) (EscapeDifficulty_\w+\()', 'static $1 $2'
$harness = @'
using System;
using System.Collections.Generic;
using System.Globalization;
public class EscapeDifficultyRegression {
    class unit { public int Owner=1; public string Type="EscapeDebugSpore"; public double XP; }
    class unitgroup { public int Count; }
    class point { public double Distance=4; }
    class trigger { public bool Enabled=true; }
    const int c_playerTypeUser=1,c_playerStatusActive=1,c_gameCatalogBehavior=1,c_gameCatalogUnit=2,
        c_gameCatalogEffect=3,c_gameCatalogWeapon=4,c_fixedPrecisionAny=-1,c_messageAreaChat=0,c_keyNumPad1=42,
        c_unitCountAll=0,c_allianceIdPassive=0,c_timeGame=0,c_playerAny=16,c_abilEffectStageCast=6,c_keyModifierStateIgnore=0;
    static int humans=3, clicks, searches, lastOwner, lastCount;
    static bool blocked;
    static double xpDelta;
    static string ability="EscapeSpawn1", spawned, message="4";
    static unit source=new unit();
    static Dictionary<string,double> fields=new Dictionary<string,double>();
    static int PlayerType(int p) { return p<=humans?1:0; }
    static int PlayerStatus(int p) { return PlayerType(p); }
    static int StringLength(string s) { return s.Length; }
    static string StringSub(string s,int a,int b) { return s.Substring(a-1,b-a+1); }
    static int StringToInt(string s) { int i; return int.TryParse(s,out i)?i:0; }
    static double StringToFixed(string s) { return double.Parse(s,CultureInfo.InvariantCulture); }
    static string FixedToString(double x,int _) { return x.ToString(CultureInfo.InvariantCulture); }
    static string IntToString(int x) { return x.ToString(); }
    static string IntToText(int x) { return IntToString(x); }
    static double IntToFixed(int x) { return x; }
    static int MaxI(int a,int b) { return Math.Max(a,b); }
    static double MaxF(double a,double b) { return Math.Max(a,b); }
    static string CatalogFieldValueGet(int a,string b,string c,int d) { return "100"; }
    static bool CatalogFieldValueSet(int a,string b,string c,int d,string e) { fields[b+"/"+c+"/"+d]=StringToFixed(e); return true; }
    static string StringExternal(string s) { return s; }
    static void UIDisplayMessage(int a,int b,string c) {}
    static int PlayerGroupAll() { return 0; }
    static int PlayerGroupSingle(int a) { return a; }
    static string EventChatMessage(bool a) { return message; }
    static int EventKeyPressed() { return 42; }
    static int EventPlayer() { return 1; }
    static unit EventUnit() { return source; }
    static int UnitGetOwner(unit u) { return u.Owner; }
    static string UnitGetType(unit u) { return u.Type; }
    static string AbilityCommandGetAbility(string s) { return s; }
    static string EventUnitAbility() { return ability; }
    static double EventUnitXPDelta() { return xpDelta; }
    static double UnitXPGetCurrentXP(unit u,string behavior) { return u.XP; }
    static void UnitXPSetCurrentXP(unit u,string behavior,double xp) {
        Check(!TriggerIsEnabled(gt_escapeDifficultyXP),"Recursive XP adjustment was not guarded");
        u.XP=xp;
    }
    static point UnitGetPosition(unit u) { return new point(); }
    static point PointWithOffsetPolar(point p,double d,double a) { return p; }
    static point UnitTypePlacementFromPoint(string a,int b,point p,double c) { searches++; return blocked?null:p; }
    static int RegionEntireMap() { return 1; }
    static bool RegionContainsPoint(int r,point p) { return true; }
    static double DistanceBetweenPoints(point a,point b) { return b.Distance; }
    static unitgroup UnitCreate(int n,string u,int flags,int owner,point p,double f) {
        if(flags!=0) throw new Exception("Placement was ignored");
        clicks++; lastCount=n; lastOwner=owner; spawned=u; return new unitgroup{Count=n};
    }
    static int UnitGroupCount(unitgroup u,int t) { return u.Count; }
    static void PlayerSetAlliance(int a,int b,int c,bool d) {}
    static trigger TriggerCreate(string a) { return new trigger(); }
    static bool TriggerIsEnabled(trigger t) { return t.Enabled; }
    static void TriggerEnable(trigger t,bool enabled) { t.Enabled=enabled; }
    static void TriggerAddEventUnitGainExperience(trigger t,unit u) {}
    static void TriggerAddEventMapInit(trigger t) {}
    static void TriggerAddEventTimeElapsed(trigger t,double s,int a) {}
    static void TriggerAddEventChatMessage(trigger t,int a,string s,bool x) {}
    static void TriggerAddEventKeyPressed(trigger t,int a,int b,bool c,int d,int e,int f) {}
    static string AbilityCommand(string s,int i) { return s; }
    static void TriggerAddEventUnitAbility(trigger t,unit u,string a,int n,bool b) {}
    static void Check(bool value,string label) { if(!value) throw new Exception(label); }
    static void Reset() {
        Array.Clear(gv_escapeVotes,0,gv_escapeVotes.Length);
        Array.Clear(gv_escapePlusVotes,0,gv_escapePlusVotes.Length);
        gv_escapeVoting=true; gv_escapeDifficulty=2; gv_escapePlus=0; fields.Clear();
    }
    public static void Run() {
        EscapeDifficulty_Init();
        Check(EscapeDifficulty_ParsePlus("4")==1 && EscapeDifficulty_ParsePlus("4 300")==300
            && EscapeDifficulty_ParsePlus("4 301")==0 && EscapeDifficulty_ParsePlus("4 6a")==0
            && EscapeDifficulty_ParsePlus("4 1 2")==0, "Invalid Brutal+ parsing");
        EscapeDifficulty_DebugSpawn(false,true);
        Check(clicks==0, "Spawned before difficulty selection");
        EscapeDifficulty_Vote(1,2,0);
        EscapeDifficulty_Vote(1,4,300);
        EscapeDifficulty_Vote(2,1,0);
        EscapeDifficulty_Finish(false,true);
        Check(gv_escapeDifficulty==1 && gv_escapePlus==0, "Tie or duplicate vote was resolved incorrectly");
        Reset();
        EscapeDifficulty_Vote(1,4,3);
        EscapeDifficulty_Vote(2,4,5);
        EscapeDifficulty_Vote(3,3,0);
        Check(!gv_escapeVoting && gv_escapeDifficulty==4 && gv_escapePlus==5, "Max Brutal+ vote must win");
        Check(Math.Abs(fields["EscapeMonster1/LifeMax/7"]-135.0)<0.001, "Difficulty factors applied incorrectly");
        Check(!fields.ContainsKey("EscapeSCVVeterancy/XPFraction[Kills]/1"), "Attempted a read-only XP write");
        source.Type="SCV2"; source.XP=150.0; xpDelta=50.0;
        EscapeDifficulty_OnXP(false,true);
        Check(Math.Abs(source.XP-187.5)<0.001, "Brutal+ should scale only the XP event delta");
        gv_escapeXPFactor=0.5;
        EscapeDifficulty_OnXP(false,true);
        Check(Math.Abs(source.XP-162.5)<0.001, "Easy XP should reduce only this gain");
        EscapeDifficulty_AddDebugXP(source,1390.0);
        Check(Math.Abs(source.XP-1552.5)<0.001, "Debug XP must not be scaled");
        source.Type="EscapeDebugSpore";
        ability="EscapeSpawn20";
        EscapeDifficulty_DebugSpawn(false,true);
        Check(clicks==1 && lastCount==1 && lastOwner==7 && spawned=="EscapeMonster20", "Click did not spawn exactly one selected enemy");
        blocked=true; searches=0;
        EscapeDifficulty_DebugSpawn(false,true);
        Check(clicks==1 && searches==8, "Blocked placement search did not stop safely");
    }
'@
Add-Type -TypeDefinition ($harness + "`n" + $converted + "`n}") -IgnoreWarnings
[EscapeDifficultyRegression]::Run()
Write-Output 'PASS: difficulty votes, scaling and debug spawn against mocked natives; all 20 catalog entries linked.'
