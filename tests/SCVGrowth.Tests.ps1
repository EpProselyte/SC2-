$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$source = Get-Content -LiteralPath (Join-Path $root 'SCVGrowth.galaxy') -Raw
$catalog = New-Object System.Xml.XmlDocument
$catalog.Load((Join-Path $root 'Base.SC2Data\GameData\BehaviorData.xml'))
$veterancy = $catalog.SelectSingleNode('/Catalog/CBehaviorVeterancy[@id="EscapeSCVVeterancy"]')
$levels = @($veterancy.SelectNodes('VeterancyLevelArray[@MinVeterancyXP]') | ForEach-Object { [int]$_.MinVeterancyXP })
if ($levels.Count -ne 20 -or !$veterancy.SelectSingleNode('Flags[@index="CombineXP" and @value="1"]')) {
    throw 'Expected an additive 20-level XP curve'
}

$source = $source -replace '\bfixed\b', 'double'
$source = $source -replace '\babilcmd\b', 'string'
$source = $source -replace '(?m)^trigger ', 'static trigger '
$source = $source -replace '(?m)^int\[7\] (gv_scv\w+);', 'static int[] $1 = new int[7];'
$source = $source -replace '(?m)^double\[7\] (gv_scv\w+);', 'static double[] $1 = new double[7];'
$source = $source -replace '\bpoint (?=\w+\s*[,)=;])', 'int '
$source = $source -replace '\b(finish|aim) == null', '$1 == -1'
$source = $source -replace '(?m)^unit\[7\] (gv_scv\w+);', 'static unit[] $1 = new unit[7];'
$source = $source -replace '(?m)^unitgroup\[7\] (gv_scv\w+);', 'static unitgroup[] $1 = new unitgroup[7];'
$source = $source -replace '(?m)^unit\[512\] (gv_scv\w+);', 'static unit[] $1 = new unit[512];'
$source = $source -replace '(?m)^int gv_scvRecklessTick;', 'static int gv_scvRecklessTick;'
$source = $source -replace '(?m)^int gv_scvMinerTime;', 'static int gv_scvMinerTime;'
$source = $source -replace '(?m)^(void|bool|int|string|unit|unitgroup|double) (SCVGrowth_\w+\()', 'static $1 $2'
$harness = @'
using System;
using System.Collections.Generic;
public static class GrowthHarness {
    class unit {
        public int Owner=1, Momentum, StationStacks, CampfireStacks, Position;
        public string Type="SCV2";
        public double XP, Life=210, Shields, PromiseDuration=35, Energy, Custom;
        public bool RecentlyDamaged, Dead, UnderConstruction;
        public unit Transport, Passenger;
        public HashSet<string> Markers=new HashSet<string>();
        public HashSet<unit> TrackingSources=new HashSet<unit>();
    }
    class unitgroup { public unit First; public int Count; public List<unit> Members; }
    static List<unit> WaveTargets;
    static readonly Dictionary<unit,int> WaveHits = new Dictionary<unit,int>();
    static readonly Dictionary<int,double[]> WavePoints = new Dictionary<int,double[]>();
    static int WaveWaits;
    static void Wait(double delay,int kind) { Check(delay==0.0625,"Wrong wave interval"); WaveWaits++; }
    static int Point(double x,double y) {
        int id=-2-WavePoints.Count;
        WavePoints[id]=new[]{x,y};
        return id;
    }
    class trigger {}
    static unit Actor;
    static unit ProgressUnit, Target, Killer;
    static unit Building, Pool, Pylon;
    static unit SupplyBox, SupplyWorker;
    static unit CampfireOne, CampfireTwo, CampfireCandidate;
    static double LastCircleRadius;
    static int LastCircleCenter;
    static int ScatterEnemyCount;
    static int BreakerShots;
    static int SupplyReceiver;
    static int[] CompletedBuildings=new int[7];
    static int[] StarArrays=new int[7];
    static int Pings;
    static double RevealDuration;
    static unit ScanPickup;
    static int Stations;
    static Dictionary<string,string> EngineerFields=new Dictionary<string,string>();
    static int Rallies;
    static bool HasGear;
    static unit DamageSource;
    static string DamageEffect="FusionCutter2";
    static int EffectsCreated;
    static int WarmBeam, FullBeam;
    static unit Worker = new unit();
    static string Command;
    static int[] Cost;
    static int[] Minerals=new int[7], Gas=new int[7], PartsA=new int[7], PartsB=new int[7];
    static unit DroppedPart, LastCreated;
    static HashSet<int> XPEnabled = new HashSet<int>();
    static Dictionary<string,int> Upgrades = new Dictionary<string,int>();
    static List<string> Messages = new List<string>();
    static HashSet<string> ResetAbilities = new HashSet<string>();
    const int c_meleeOptionXPGainDisable=0, c_playerPropMinerals=1, c_playerPropVespene=2,
        c_playerPropOperAdd=3, c_targetFilterDead=32, c_messageAreaSubtitle=4,
        c_abilEffectStageCast=5, c_timeGame=6, c_techCountCompleteOnly=7, c_playerTypeUser=8,
        c_unitPropLife=9, c_unitPropLifeMax=10, c_unitPropCurrent=11, c_unitPropShields=12,
        c_unitDamageTypeAny=13, c_unitDamageEither=14, c_unitDamageNonFatal=15,
        c_spendLocationAll=16, c_unitAbilStageComplete=17, c_unitAttributeHeroic=18,
        c_unitProgressStageComplete=19, c_allianceIdPassive=20, c_targetFilterStructure=0,
        c_targetFilterUnderConstruction=33, c_gameCatalogAbil=21, c_unitCountAlive=22,
        c_unitAttributeStructure=23, c_unitPropEnergy=24, c_playerAny=25,
        c_targetFilterMissile=2, c_targetFilterHidden=34, c_unitAllianceEnemy=26, c_gameCatalogUnit=27,
        c_playerPropOperSubtract=28, c_playerPropTerrazine=29, c_playerPropCustom=30,
        c_unitAllianceAllyExcludeSelf=31, c_targetFilterGround=3, c_unitCreateIgnorePlacement=32, c_orderQueueReplace=35,
        c_unitVitalLife=36, c_abilEffectStageFinish=37, c_targetFilterAir=4, c_targetFilterInvulnerable=38,
        c_targetFilterStasis=39, c_unitBehaviorChangeIncrease=40, c_unitAttributeMassive=41, c_targetFilterItem=5;
    static void Check(bool value,string label) { if(!value) throw new Exception(label); }
    static void MeleeSetOption(int p,int option,bool state) { Check(!state,"Combat XP disabled"); XPEnabled.Add(p); }
    static unit EventUnit() { return Actor; }
    static unit EventUnitProgressUnit() { return ProgressUnit; }
    static unit EventUnitTarget() { return Target; }
    static unit EventUnitTargetUnit() { return Target; }
    static int EventPlayer() { return 1; }
    static bool UnitIsAlive(unit u) { return !u.Dead; }
    static unit Cargo;
    static unit UnitCargo(unit u,int index) { return index==1 ? (u.Passenger ?? Cargo) : null; }
    static void UnitRemove(unit u) { u.Dead=true; }
    static unit libNtve_gf_KillingUnit() { return Killer; }
    static bool PlayerGetAlliance(int player,int alliance,int other) { return other==3 || (player==3 && other==1); }
    static bool libNtve_gf_UnitIsUnderConstruction(unit u) { return u.UnderConstruction; }
    static void UnitSetOwner(unit u,int player,bool changeColor) { u.Owner=player; }
    static bool Equipment_ImproveWorn(int player) { return HasGear; }
    static bool Equipment_TryGrantLevel(int player,int item,int level) { SupplyReceiver=player; return true; }
    static double UnitGetCustomValue(unit u,int index) { return u.Custom; }
    static void UnitSetCustomValue(unit u,int index,double value) { u.Custom=value; }
    static string UnitGetType(unit u) { return u.Type; }
    static int UnitGetOwner(unit u) { return u.Owner; }
    static string EventUnitAbility() { return Command; }
    static string AbilityCommandGetAbility(string link) { return link; }
    static void PlayerModifyPropertyInt(int p,int prop,int op,int n) {
        Check(op==c_playerPropOperAdd || op==c_playerPropOperSubtract,"Unexpected resource operation");
        (prop==c_playerPropMinerals ? Minerals : prop==c_playerPropVespene ? Gas : prop==c_playerPropTerrazine ? PartsA : PartsB)[p]
            +=op==c_playerPropOperAdd ? n : -n;
    }
    static int RegionEntireMap() { return 0; }
    static int RegionCircle(int point,double radius) { LastCircleCenter=point; LastCircleRadius=radius; return 1; }
    static int Color(double r,double g,double b) { return 0; }
    static void MinimapPing(int players,int point,double duration,int color) { Pings++; }
    static int UnitGetPosition(unit u) { return u.Position; }
    static int EventUnitTargetPoint() { return 0; }
    static double PointGetX(int point) { return WavePoints.ContainsKey(point) ? WavePoints[point][0] : point / 100; }
    static double PointGetY(int point) { return WavePoints.ContainsKey(point) ? WavePoints[point][1] : point % 100; }
    static bool PointPathingPassable(int point) { return true; }
    static void UnitCreate(int count,string id,int flags,int player,int point,double facing) {
        LastCreated=new unit { Owner=player, Type=id };
        if(id.StartsWith("EscapePrototypePart") || id.StartsWith("EscapePlunder")) DroppedPart=LastCreated;
    }
    static unit UnitLastCreated() { return LastCreated; }
    static unit UnitTransport(unit u) { return u.Transport; }
    static unit OrderTargetingUnit(string ability,unit worker) { return worker; }
    static void UnitIssueOrder(unit hero,unit worker,int queue) {
        hero.Passenger=worker; worker.Transport=hero;
    }
    static bool UnitIsSelected(unit u,int player) { return false; }
    static void UnitSelect(unit u,int player,bool selected) {}
    static bool libNtve_gf_UnitIsVisibleToPlayer(unit u,int p) { return true; }
    static int libNtve_gf_PointOffsetTowardsPoint(int from,double distance,int to) { return to; }
    static double DistanceBetweenPoints(int from,int to) {
        if(WaveTargets==null) return Math.Abs(PointGetX(to)-PointGetX(from));
        double x=PointGetX(to)-PointGetX(from), y=PointGetY(to)-PointGetY(from);
        return Math.Sqrt(x*x+y*y);
    }
    static void UnitCreateEffectPoint(unit source,string effect,int target) {
        Check(effect=="EscapeSiegeBreakerHit" && source.Type=="EscapeSiegeBreaker","Wrong bombardment effect");
        BreakerShots++;
    }
    static void UnitSetPosition(unit u,int point,bool blend) { if(WaveTargets!=null) u.Position=point; }
    static double IntToFixed(int n) { return n; }
    static int FixedToInt(double n) { return (int)n; }
    static unitgroup UnitGroupEmpty() { return new unitgroup(); }
    static void UnitGroupAdd(unitgroup g,unit u) {
        if(WaveTargets!=null) { if(g.Members==null) g.Members=new List<unit>(); g.Members.Add(u); }
        g.First=u;
    }
    static void UnitGroupRemove(unitgroup g,unit u) { if(g.First==u) g.First=null; }
    static void UnitGroupAddUnitGroup(unitgroup g,unitgroup other) { if(g.First==null) g.First=other.First; }
    static unitgroup UnitGroupFilterAlliance(unitgroup g,int player,int alliance,int count) {
        if(WaveTargets!=null) return new unitgroup { Members=WaveTargets };
        return new unitgroup { Count=ScatterEnemyCount };
    }
    static unit UnitGroupRandomUnit(unitgroup g,int mode) { return g.First; }
    static int BridgeShares, BridgeRevocations;
    static void libNtve_gf_ShareVisionofUnit(unit u,bool enable,int player) {
        Check(u!=null && player>0,"Invalid Bridge vision recipient");
        if(enable) BridgeShares++; else BridgeRevocations++;
    }
    static void VisRevealArea(int player,int region,double time,bool enabled) { RevealDuration=time; }
    static int PlayerGetPropertyInt(int player,int property) { return Minerals[player]; }
    static bool UnitGroupHasUnit(unitgroup g,unit u) { return g.Members!=null ? g.Members.Contains(u) : g.First==u; }
    static int UnitFilter(int a,int b,int c,int d) { return WaveTargets!=null && a==(1<<c_targetFilterGround) ? -99 : d; }
    static unitgroup UnitGroup(string type,int p,int region,int filter,int maximum) {
        if(WaveTargets!=null && filter==-99) return new unitgroup { Members=WaveTargets.FindAll(u=>u.Type!="WaveAir") };
        if(type=="EscapeCampfire") {
            var fire=p==1 ? CampfireOne : CampfireTwo;
            return new unitgroup { First=fire!=null && !fire.Dead && fire.Owner==p ? fire : null };
        }
        if(type=="EscapeSupplyBox") return new unitgroup { First=SupplyBox!=null && !SupplyBox.Dead ? SupplyBox : null };
        if(type=="SCV2" && p==c_playerAny && region==1) return new unitgroup { First=SupplyWorker };
        if(type==null) {
            if(p==c_playerAny) return new unitgroup { First=CampfireCandidate!=null &&
                DistanceBetweenPoints(LastCircleCenter,CampfireCandidate.Position)<=LastCircleRadius ? CampfireCandidate : null };
            Check(filter==3,"Engineer group did not exclude construction and dead units");
            return new unitgroup { First=Building!=null && Building.Owner==p ? Building : null, Count=CompletedBuildings[p] };
        }
        if(type.StartsWith("EscapePrototypePart") || type.StartsWith("EscapePlunder")) return new unitgroup {
            First=ScanPickup!=null && ScanPickup.Type==type ? ScanPickup : DroppedPart!=null && DroppedPart.Type==type ? DroppedPart : null
        };
        if(type=="EscapeBountyPool") return new unitgroup { First=Pool!=null && Pool.Owner==p ? Pool : null };
        if(type=="EscapeThorPylon") return new unitgroup { First=Pylon!=null && Pylon.Owner==p ? Pylon : null };
        if(type=="EscapeMechanicalThor") return new unitgroup();
        Check(type=="SCV2" && filter==1,"Must only target live SCVs");
        return new unitgroup { First=Worker!=null && Worker.Owner==p ? Worker : null, Count=Worker!=null && Worker.Owner==p ? 1 : 0 };
    }
    static unit UnitGroupUnit(unitgroup g,int i) {
        return g.Members!=null ? (i<=g.Members.Count ? g.Members[i-1] : null) : (i==1 ? g.First : null);
    }
    static int UnitGroupCount(unitgroup g,int mode) { return g.Count; }
    static int PlayerType(int player) { return c_playerTypeUser; }
    static int UnitBehaviorCount(unit u,string id) {
        if(id=="EscapeCampfireStructureGrowth") return u.CampfireStacks;
        if(id=="EscapeSCVMomentumStack") return u.Momentum;
        if(id=="EscapeEngineerStationBonus") return u.StationStacks;
        if(id=="EscapeSCVRecentlyDamaged") return u.RecentlyDamaged ? 1 : 0;
        return u.Markers.Contains(id) ? 1 : 0;
    }
    static void UnitBehaviorAdd(unit u,string id,unit source,int count) {
        if(id=="EscapeBunkerTrackingAlly") u.TrackingSources.Add(source);
        else if(id=="EscapeCampfireStructureGrowth") u.CampfireStacks+=count;
        else if(id=="EscapeSCVMomentumStack") u.Momentum+=count;
        else if(id=="EscapeEngineerStationBonus") u.StationStacks+=count;
        else if(id=="EscapeSCVRecentlyDamaged") u.RecentlyDamaged=true;
        else u.Markers.Add(id);
    }
    static void UnitBehaviorRemove(unit u,string id,int count) {
        if(id=="EscapeSCVMomentumStack") u.Momentum-=count;
        else if(id=="EscapeEngineerStationBonus") u.StationStacks-=count;
        else if(id=="EscapeSCVRecentlyDamaged") u.RecentlyDamaged=false;
        else u.Markers.Remove(id);
    }
    static bool UnitTypeTestAttribute(string id,int attribute) {
        if(attribute==c_unitAttributeMassive) return id=="WaveMassive";
        return attribute==c_unitAttributeStructure ? (id=="Bunker2" || id=="EngineeringBay2" || id.StartsWith("EscapeAmplifier")) : id=="Hero" || id=="Brutalisk";
    }
    static double UnitBehaviorDuration(unit u,string id) { return u.PromiseDuration; }
    static void UnitBehaviorSetDurationRemaining(unit u,string id,double value) { u.PromiseDuration=value; }
    static void UnitKill(unit unit) {
        unit.Dead=true;
        if(unit.Passenger!=null) { unit.Passenger.Transport=null; unit.Passenger=null; }
    }
    static double EventUnitDamageAmount() { return 1; }
    static double ReflectedDamage;
    static void UnitDamage(unit source,string effect,unit target,double amount) {
        Check(effect=="EscapeBridgeReflection" && source!=target,"Invalid reflection attribution");
        ReflectedDamage+=amount;
    }
    static double EventUnitDamageAttempted() { return 1; }
    static unit EventUnitDamageSourceUnit() { return DamageSource; }
    static string EventUnitDamageEffect() { return DamageEffect; }
    static int RandomInt(int min,int max) { Check(min==21 && max==84 || min==1 && (max==1 || max==2 || max==4 || max==5 || max==7 || max==10 || max==12 || max==20 || max==25 || max==50),"Wrong random range"); return min; }
    static void UnitCreateEffectUnit(unit source,string id,unit target) {
        if(id=="EscapeAlarakWaveEffects") { WaveHits[target]=WaveHits.ContainsKey(target) ? WaveHits[target]+1 : 1; return; }
        if(id=="EscapeBeamWarmBonus" || id=="EscapeBeamFullBonus") {
            Check(source==DamageSource && target==Actor,"Beam bonus did not follow its target");
            if(id=="EscapeBeamWarmBonus") WarmBeam++; else FullBeam++;
            return;
        }
        if(id=="EscapeRecklessRally") {
            Check(source==Killer && target==Killer,"Rally did not originate from the killer");
            Rallies++; return;
        }
        Check(source==DamageSource && target==Actor && id=="EscapeSCVMaliceDamage","Incorrect malice source or target");
        EffectsCreated++;
    }
    static double UnitGetPropertyFixed(unit u,int field,int mode) {
        return field==c_unitPropEnergy ? u.Energy : (field==c_unitPropLife ? u.Life : (field==c_unitPropLifeMax ? 210 : u.Shields));
    }
    static void UnitSetPropertyFixed(unit u,int field,double value) {
        if(field==c_unitPropLife) u.Life=value; else if(field==c_unitPropEnergy) u.Energy=value; else u.Shields=value;
    }
    static int MaxI(int a,int b) { return Math.Max(a,b); }
    static int MinI(int a,int b) { return Math.Min(a,b); }
    static string IntToString(int x) { return x.ToString(); }
    static int TechTreeUnitCount(int p,string id,int filter) {
        if(id=="EscapeStarArray") return StarArrays[p];
        return p==4 ? Stations : 0;
    }
    static bool CatalogFieldValueSet(int table,string id,string field,int p,string value) {
        Check(table==c_gameCatalogAbil && (id=="EscapeStructureGear" ? p==5 : p==4),"A price or range change leaked across players");
        EngineerFields[id+"/"+field]=value;
        return true;
    }
    static string CatalogFieldValueGet(int table,string id,string field,int p) {
        if(field=="CostResource[Minerals]") return "200";
        if(field=="CostResource[Vespene]") return "20";
        return "-2";
    }
    static int StringToInt(string value) { return Int32.Parse(value); }
    static double StringToFixed(string value) { return Double.Parse(value,System.Globalization.CultureInfo.InvariantCulture); }
    static int TruncI(double value) { return (int)value; }
    static double MinF(double a,double b) { return Math.Min(a,b); }
    static double MaxF(double a,double b) { return Math.Max(a,b); }
    static int StringLength(string s) { return s.Length; }
    static string StringSub(string s,int a,int b) { return s.Substring(a-1, b-a+1); }
    static int PlayerGroupSingle(int p) { return p; }
    static string StringExternal(string key) { return key; }
    static void UIDisplayMessage(int p,int area,string key) { Messages.Add(p+":"+key); }
    static void EscapeDifficulty_AddDebugXP(unit u,double xp) {
        UnitXPAddXP(u,"EscapeSCVVeterancy",xp);
    }
    static void UnitXPAddXP(unit u,string behavior,double xp) {
        Check(behavior==(u.Type=="EscapeNova" ? "EscapeNovaVeterancy" : "EscapeSCVVeterancy"),"Wrong XP behavior"); u.XP+=xp;
    }
    static double UnitXPTotal(unit u) { return u.XP; }
    static int UnitXPGetCurrentLevel(unit u,string behavior) {
        Check(behavior=="EscapeSCVVeterancy","Wrong XP behavior");
        int level=0; double remaining=u.XP;
        foreach(int increment in Cost) {
            if(remaining<increment) break;
            remaining-=increment; level++;
        }
        return level;
    }
    static void libNtve_gf_SetUpgradeLevelForPlayer(int p,string id,int level) { Upgrades[p+":"+id]=level; }
    static int TechTreeUpgradeCount(int p,string id,int filter) {
        int level; return Upgrades.TryGetValue(p+":"+id,out level) ? level : 0;
    }
    static trigger TriggerCreate(string fn) { return new trigger(); }
    static string AbilityCommand(string link,int index) { return link.StartsWith("EscapeTalentChoices") ? link+":"+index : link; }
    static void UnitAbilityReset(unit u,string command,int location) {
        Check(location==c_spendLocationAll,"Reset did not include all recharge locations");
        ResetAbilities.Add(command);
    }
    const int c_unitAbilStageExecute=0;
    static void TriggerAddEventUnitAbility(trigger t,unit u,string a,int stage,bool shared) {}
    static void TriggerAddEventTimeElapsed(trigger t,double time,int type) {}
    static void TriggerAddEventTimePeriodic(trigger t,double time,int type) {}
    static void TriggerAddEventUnitDamaged(trigger t,unit u,int type,int mode,string effect) {}
    static void TriggerAddEventUnitHealed(trigger t,unit u,int vital,string effect) {}
    static void TriggerAddEventUnitBehaviorChange(trigger t,unit u,string behavior,int change) {}
    static string EventUnitBehavior() { return Command; }
    static double EventUnitHealAmount() { return 12; }
    static void TriggerAddEventUnitConstructProgress(trigger t,unit u,int stage) {}
    static void TriggerAddEventUnitAttacked2(trigger t,unit victim,unit attacker) {}
    static void TriggerAddEventUnitDied(trigger t,unit u) {}
    static void TriggerAddEventUnitSelected(trigger t,unit u,int player,bool selected) {}
    static void TriggerAddEventUnitChangeOwner(trigger t,unit u) {}
    public static void Run(int[] levels) {
        Cost=levels;
        SCVGrowth_Setup(false,true);
        Check(XPEnabled.SetEquals(new[] {1,2,3,4,5,6}),"Combat XP is not enabled for all players");
        Actor=Worker; Command="EscapeTalentChoices1:1";
        SCVGrowth_LearnTalent(false,true);
        Check(Upgrades.Count==0 && Messages.Contains("1:EscapeSkill/Unavailable"),"A level-0 worker learned a skill");
        Command="EscapeTalentChoices1:15";
        SCVGrowth_LearnTalent(false,true);
        Command="EscapeTalentChoices1:14";
        SCVGrowth_LearnTalent(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeSCVChipSelected",0)==1 &&
              TechTreeUpgradeCount(1,"EscapeSCVChipSurvivalLearned",0)==1 &&
              TechTreeUpgradeCount(1,"EscapeSCVChipFortitudeLearned",0)==0 &&
              TechTreeUpgradeCount(2,"EscapeSCVChipSelected",0)==0,
              "Initial chip choice was not mutually exclusive and player-local");
        SCVGrowth_UpdateChip(1,9);
        Check(TechTreeUpgradeCount(1,"EscapeCampfireHopeLearned",0)==0,"Hope fire unlocked below level 10");
        SCVGrowth_UpdateChip(1,10);
        SCVGrowth_UpdateChip(1,0);
        SCVGrowth_UpdateChip(2,20);
        Check(TechTreeUpgradeCount(1,"EscapeCampfireHopeLearned",0)==1 &&
              TechTreeUpgradeCount(2,"EscapeCampfireHopeLearned",0)==0,
              "Hope upgrade was lost on respawn or leaked to an unqualified player");
        ProgressUnit=new unit { Type="EscapeCampfire" };
        SCVGrowth_CampfireCompleted(false,false);
        Check(TechTreeUpgradeCount(1,"EscapeCampfireBuildHistory",0)==0,"Check-only event advanced cooldown");
        SCVGrowth_CampfireCompleted(false,true);
        SCVGrowth_CampfireCompleted(false,true);
        ProgressUnit=new unit { Type="EscapeCampfire", Owner=2 };
        SCVGrowth_CampfireCompleted(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeCampfireBuildHistory",0)==1 &&
              TechTreeUpgradeCount(2,"EscapeCampfireBuildHistory",0)==0,"Cooldown counted a duplicate or another player's build");
        ProgressUnit=new unit { Type="EscapeCampfire" };
        SCVGrowth_CampfireCompleted(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeCampfireBuildHistory",0)==2,"Second completed campfire was not counted");
        CampfireOne=new unit { Owner=1, Type="EscapeCampfire" };
        CampfireTwo=new unit { Owner=3, Type="EscapeCampfire" };
        CampfireCandidate=new unit { Owner=3, Type="Bunker2", UnderConstruction=true };
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeCampfireHopeLearned",1);
        SCVGrowth_UpdateCampfireGrowth(1);
        Check(LastCircleRadius==7,"A normal campfire searched past its original radius");
        CampfireTwo.Markers.Add("EscapeCampfireAmplified");
        SCVGrowth_UpdateCampfireGrowth(3);
        Check(LastCircleRadius==14 && CampfireCandidate.CampfireStacks==1,
              "Amplification did not double the radius, or two campfires claimed one target");
        var claimed=CampfireCandidate;
        CampfireCandidate=null; SCVGrowth_UpdateCampfireGrowth(1);
        Check(claimed.CampfireStacks==2,"A claim stopped after the target left the scan radius");
        claimed.UnderConstruction=false; SCVGrowth_UpdateCampfireGrowth(1);
        Check(claimed.CampfireStacks==2,"Completed building kept growing or lost permanent growth");
        CampfireOne.Dead=true; SCVGrowth_UpdateCampfireGrowth(1);
        Check(claimed.CampfireStacks==2,"Campfire death removed permanent growth");
        CampfireCandidate=new unit { Owner=2, Type="Bunker2", UnderConstruction=true };
        SCVGrowth_UpdateCampfireGrowth(3);
        Check(CampfireCandidate.CampfireStacks==0,"Campfire grew an opposing building");
        CampfireCandidate=null;
        CampfireOne=null; CampfireTwo=null;
        var trackingBunker=new unit { Owner=1, Type="Bunker2", Passenger=new unit() };
        var alliedTurret=new unit { Owner=3, Type="MissileTurret2" };
        CampfireCandidate=alliedTurret;
        SCVGrowth_BunkerTrackingPulse(trackingBunker);
        SCVGrowth_BunkerTrackingPulse(trackingBunker);
        Check(LastCircleRadius==6 && alliedTurret.TrackingSources.Count==1 &&
              trackingBunker.Markers.Contains("EscapeBunkerTrackingSelf"),"A tracking source stacked with itself or used the wrong range");
        var otherBunker=new unit { Owner=3, Type="Bunker2", Passenger=new unit { Owner=3 } };
        SCVGrowth_BunkerTrackingPulse(otherBunker);
        Check(alliedTurret.TrackingSources.Count==2,"A distinct allied bunker did not contribute a stack");
        var enemyTurret=new unit { Owner=2, Type="MissileTurret2" };
        CampfireCandidate=enemyTurret;
        SCVGrowth_BunkerTrackingPulse(trackingBunker);
        alliedTurret.UnderConstruction=true;
        Check(enemyTurret.TrackingSources.Count==0 && !SCVGrowth_BunkerTrackingTarget(trackingBunker,alliedTurret)
            && !SCVGrowth_BunkerTrackingTarget(trackingBunker,trackingBunker),"Tracking reached an enemy, unfinished target, or its own source");
        CampfireCandidate=new unit { Owner=3, Type="EscapeSentryGun" };
        trackingBunker.Passenger.Type="Marine";
        SCVGrowth_BunkerTrackingPulse(trackingBunker);
        Check(CampfireCandidate.TrackingSources.Count==0,"A non-SCV occupant activated tracking");
        CampfireCandidate=null;
        var promised=new unit { Life=200 };
        promised.Markers.Add("EscapeFortitudePromise");
        Actor=promised; Target=new unit { Type="SCV2" };
        SCVGrowth_PromiseUnderAttack(false,true);
        Check(promised.PromiseDuration==35,"A regular attack shortened the promise");
        Target.Type="Hero"; SCVGrowth_PromiseUnderAttack(false,true);
        Check(promised.PromiseDuration==30,"A heroic attacker did not shorten the promise by five seconds");
        promised.Markers.Add("EscapeFortitudeVerdict");
        SCVGrowth_ResolvePromise(promised);
        Check(promised.Dead && !promised.Markers.Contains("EscapeFortitudeVerdict"),"Partial heal did not resolve as death");
        var healed=new unit();
        healed.Markers.Add("EscapeFortitudeVerdict");
        SCVGrowth_ResolvePromise(healed);
        Check(!healed.Dead && !healed.Markers.Contains("EscapeFortitudeVerdict"),"Full heal was not successful");
        var replacement=new unit { Life=1 };
        SCVGrowth_ResolvePromise(replacement);
        Check(!replacement.Dead,"Stale promise killed a replacement SCV");
        Worker.XP=499.99;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeKhaydarinUnlocked",0)==0 &&
              TechTreeUpgradeCount(1,"EscapeRepairStationUnlocked",0)==0,"Advanced build unlocked below 500 XP");
        Worker.XP=500;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeKhaydarinUnlocked",0)==1 &&
              TechTreeUpgradeCount(1,"EscapeRepairStationUnlocked",0)==0,"Only the Monolith should unlock at 500 XP");
        Worker.XP=749.99;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeRepairStationUnlocked",0)==0,"Repair Station unlocked below 750 XP");
        Worker.XP=750;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeRepairStationUnlocked",0)==1 &&
              TechTreeUpgradeCount(2,"EscapeKhaydarinUnlocked",0)==0 &&
              TechTreeUpgradeCount(2,"EscapeRepairStationUnlocked",0)==0,"Repair Station unlock failed or leaked to another player");
        Worker.XP=0;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeKhaydarinUnlocked",0)==1 &&
              TechTreeUpgradeCount(1,"EscapeRepairStationUnlocked",0)==1,"Replacing an SCV revoked earned build unlocks");
        Worker.XP=1000;
        Check(SCVGrowth_CurrentTalentMenu(1,UnitXPGetCurrentLevel(Worker,"EscapeSCVVeterancy"))=="","Combat unlocked at 5 instead of 6");
        Worker.XP=1400;
        SCVGrowth_RefreshTalents(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeSCVCombatMenu",0)==1,"Combat did not unlock at level 6");
        Worker.XP=0;
        Actor=new unit { Type="EscapeDebugSpore" };
        Command="EscapeDebugResources"; Minerals[1]=100;
        SCVGrowth_DebugCommand(false,true);
        Check(Minerals[1]==10100 && Gas[1]==10000 && Minerals[2]==0,"Resource grant is not additive or player-local");
        Command="EscapeDebugXP";
        for(int click=0;click<9;click++) SCVGrowth_DebugCommand(false,true);
        Check(UnitXPGetCurrentLevel(Worker,"EscapeSCVVeterancy")<20,"Reached max too early");
        SCVGrowth_DebugCommand(false,true);
        Check(UnitXPGetCurrentLevel(Worker,"EscapeSCVVeterancy")==20,"Ten clicks did not reach max");
        Actor=Worker; Command="EscapeTalentChoices1:11";
        SCVGrowth_LearnTalent(false,true);
        Check(!Upgrades.ContainsKey("1:EscapeSCVRapidContractLearned"),"A stale advanced command skipped combat");
        string[] families={"Combat","Defense","Support","Engineering","Advanced"};
        string[] choices={"EscapeTalentChoices1:1","EscapeTalentChoices1:5","EscapeTalentChoices1:7","EscapeTalentChoices1:8","EscapeTalentChoices1:11"};
        for(int step=0;step<families.Length;step++) {
            SCVGrowth_UpdateTalentMenus(1,20);
            foreach(string family in families)
                Check(TechTreeUpgradeCount(1,"EscapeSCV"+family+"Menu",0)==(family==families[step]?1:0),"Level jump exposed the wrong menu at "+families[step]);
            Command=choices[step]; SCVGrowth_LearnTalent(false,true);
        }
        Check(TechTreeUpgradeCount(1,"EscapeSCVRapidContractLearned",0)==1 && SCVGrowth_CurrentTalentMenu(1,20)=="","Advanced must be the final one-time choice");
        Actor=new unit { Owner=6, XP=13900 }; Command="EscapeTalentChoices1:23";
        SCVGrowth_LearnTalent(false,true);
        for(int step=0;step<4;step++) {
            Command=choices[step]; SCVGrowth_LearnTalent(false,true);
        }
        Command="EscapeTalentChoices2:2"; SCVGrowth_LearnTalent(false,true);
        Check(TechTreeUpgradeCount(6,"EscapeScepter",0)==1 && TechTreeUpgradeCount(6,"EscapeSCVAdvancedLearned",0)==1
              && TechTreeUpgradeCount(1,"EscapeScepter",0)==0,"Selecting Scepter did not apply its real upgrade to the correct player");
        Actor=new unit { Owner=6, XP=13900 }; Command="EscapeTalentChoices2:15"; SCVGrowth_LearnTalent(false,true);
        Check(TechTreeUpgradeCount(6,"EscapeSCVLongBlinkLearned",0)==0,"A second SCV allowed a second advanced talent");
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeScepter",0);
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVAdvancedLearned",0);
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVChipSelected",0);
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVChipMinerLearned",0);
        Actor=Worker;
        Command="EscapeTalentChoices1:5"; SCVGrowth_LearnTalent(false,true);
        Command="EscapeTalentChoices1:4"; SCVGrowth_LearnTalent(false,true);
        Check(Upgrades.ContainsKey("1:EscapeSCVCloakLearned") && !Upgrades.ContainsKey("1:EscapeSCVShieldLearned"),
              "Worker learned multiple defense alternatives");
        Command="EscapeTalentChoices1:7"; SCVGrowth_LearnTalent(false,true);
        Command="EscapeTalentChoices1:8"; SCVGrowth_LearnTalent(false,true);
        Command="EscapeTalentChoices1:1"; SCVGrowth_LearnTalent(false,true);
        Command="EscapeTalentChoices1:0";
        SCVGrowth_LearnTalent(false,true);
        Check(Upgrades.ContainsKey("1:EscapeSCVBlinkLearned") && !Upgrades.ContainsKey("1:EscapeSCVChargeLearned"),
              "Worker learned multiple combat alternatives");
        Worker.Life=100; SCVGrowth_RecordDamage(false,true);
        SCVGrowth_RefreshTalents(false,true);
        Check(Worker.Life==100,"Recently damaged worker was healed");
        Worker.RecentlyDamaged=false;
        SCVGrowth_RefreshTalents(false,true);
        Check(Math.Abs(Worker.Life-102.1)<0.0001,"Regeneration did not restore one percent maximum life");
        Worker.Life=100; SCVGrowth_UpdateMomentum(Worker);
        Check(Worker.Momentum==5,"Momentum did not scale with missing life");
        Worker.Life=210; SCVGrowth_UpdateMomentum(Worker);
        Check(Worker.Momentum==0,"Momentum persisted after healing");
        DamageSource=Worker; Actor=new unit { Owner=2 };
        SCVGrowth_ApplyMalice(false,true);
        Check(EffectsCreated==0,"Malice activated without being learned");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVMaliceLearned",1);
        SCVGrowth_ApplyMalice(false,true);
        DamageEffect="EscapeSCVMaliceDamage";
        SCVGrowth_ApplyMalice(false,true);
        Check(EffectsCreated==1,"Malice did not trigger exactly once");
        Actor=Worker; Worker.Life=100; Worker.Shields=50;
        SCVGrowth_UseRapidContract(false,true);
        Check(Worker.Life==20 && Worker.Shields==10,"Contract did not charge 80 percent of current life and shields");
        Check(ResetAbilities.Count==11 && ResetAbilities.Contains("EscapeSCVGrenade") && ResetAbilities.Contains("EscapeSCVSuperStim")
              && ResetAbilities.Contains("EscapeSCVPulse") && ResetAbilities.Contains("EscapeSCVResourceScan")
              && ResetAbilities.Contains("EscapeSCVShadowCannon")
              && !ResetAbilities.Contains("EscapeSCVRapidContract"),"Contract did not reset the new cooldowns or reset itself");
        Killer=new unit { Owner=2, XP=13900 };
        libNtve_gf_SetUpgradeLevelForPlayer(2,"EscapeSCVChipRecklessLearned",1);
        Actor=new unit { Owner=3 };
        SCVGrowth_RecklessKill(false,true);
        Check(gv_scvRecklessKills[2]==0 && Rallies==0,"Ally kill granted a reward");
        Actor.Owner=4;
        for(int i=0;i<39;i++) SCVGrowth_RecklessKill(false,true);
        Check(Rallies==39 && gv_scvRecklessCredits[2]==0,"Reward unlocked before 40 eligible kills");
        SCVGrowth_RecklessKill(false,true);
        Check(gv_scvRecklessCredits[2]==1 && gv_scvRecklessCredits[1]==0,"Reward not isolated to the killer");
        Actor=new unit { Owner=2, Type="EngineeringBay2" };
        SCVGrowth_RecklessImprove(false,true);
        Check(gv_scvRecklessCredits[2]==1,"Failed upgrade spent the reward");
        HasGear=true; SCVGrowth_RecklessImprove(false,true); SCVGrowth_RecklessImprove(false,true);
        Check(gv_scvRecklessCredits[2]==0 && TechTreeUpgradeCount(2,"EscapeRecklessCanImprove",0)==0,"Reward was reusable");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeSCVChipEngineerLearned",1);
        var engineer=new unit { Owner=4 };
        var engineers=new unitgroup { First=engineer };
        Building=new unit { Type="Bunker2", Owner=4, Life=100 };
        Stations=2;
        SCVGrowth_UpdateEngineer(4,14,engineers);
        Check(Building.Life==100 && EngineerFields["TerranBuild2/Range"]=="7" &&
              EngineerFields["ProtossBuild/Range"]=="7","Range or tier-14 healing wrong");
        SCVGrowth_UpdateEngineer(4,15,engineers);
        Check(Building.Life==104 && Building.StationStacks==0,"Fire suppression did not unlock at level 15");
        var engineerDrone=LastCreated;
        Check(engineerDrone!=null && engineerDrone.Type=="EscapeEngineerDrone","Fire suppression healed without deploying a drone");
        Building.Life=100;
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeScepter",1);
        SCVGrowth_UpdateEngineer(4,15,engineers);
        Check(Building.Life==106 && LastCreated==engineerDrone,"Fire suppression did not reuse one drone and heal by six");
        SCVGrowth_UpdateEngineer(4,15,engineers);
        Check(engineerDrone.Dead,"The fire suppression drone remained after its building recovered");
        var damagedStation=new unit { Owner=4, Type="Bunker2", Life=100 };
        SCVGrowth_EngineerBuilding(damagedStation,1,0);
        var lostDrone=LastCreated;
        damagedStation.Owner=2;
        SCVGrowth_ClearRepairDrones();
        Check(lostDrone.Dead,"An ownership change left the original repair drone alive");
        ProgressUnit=new unit { Owner=4, Type="Bunker2" };
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(!ProgressUnit.Markers.Contains("EscapeEngineerBurstWeak"),"Unresearched burst penalized a new building");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeEngineerBurstLearned",1);
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(ProgressUnit.Markers.Contains("EscapeEngineerBurstWeak"),"Researched burst did not penalize new construction");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeEngineerBurstLearned",0);
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeScepter",0);
        SCVGrowth_UpdateEngineer(4,20,engineers);
        Check(Building.Markers.Contains("EscapeEngineerBlueprint") && Building.StationStacks==2,"Blueprint bonuses did not unlock at level 20");
        Stations=1; SCVGrowth_UpdateEngineer(4,0,engineers);
        Check(Building.StationStacks==1,"Lost engineering bay left stale structure bonuses");
        Actor=new unit { Owner=4, Type="EngineeringBay2" }; Command="EscapeEngineerSpeedMode";
        Actor.UnderConstruction=true;
        SCVGrowth_SwitchEngineerMode(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeEngineerFastMode",0)==0,"A bay under construction changed mode");
        Actor.UnderConstruction=false;
        SCVGrowth_SwitchEngineerMode(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeEngineerFastMode",0)==0,"Fast mode bypassed research");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeEngineerFastResearch",1);
        SCVGrowth_UpdateEngineer(4,0,engineers);
        Check(engineer.Markers.Contains("EscapeEngineerFastBuild") && EngineerFields["TerranBuild2/Range"]=="0" &&
              EngineerFields["ProtossBuild/Range"]=="0","Completed research did not automatically select fast mode");
        Command="EscapeEngineerRangeMode";
        SCVGrowth_SwitchEngineerMode(false,true); SCVGrowth_UpdateEngineer(4,0,engineers);
        Check(!engineer.Markers.Contains("EscapeEngineerFastBuild") && EngineerFields["TerranBuild2/Range"]=="6","Range mode left stale fast buff");
        SCVGrowth_UpdateEngineer(4,0,engineers);
        Check(TechTreeUpgradeCount(4,"EscapeEngineerFastMode",0)==0,"A later refresh overrode the manual mode");
        Actor=Building; Building.Owner=2;
        SCVGrowth_EngineerOwnerChanged(false,true);
        Check(Building.StationStacks==0 && !Building.Markers.Contains("EscapeEngineerBlueprint"),"Transferred building retained former owner's bonuses");
        libNtve_gf_SetUpgradeLevelForPlayer(5,"EscapeSCVChipConstructorLearned",1);
        Building=new unit { Owner=5, Type="Bunker2", Life=105 };
        CompletedBuildings[5]=20; CompletedBuildings[3]=29;
        SCVGrowth_UpdateConstructor(5,14);
        Check(!Building.Markers.Contains("EscapeConstructorInsurance"),"Insurance unlocked below 15");
        SCVGrowth_UpdateConstructor(5,20);
        Check(Building.Markers.Contains("EscapeConstructorInsurance") &&
              TechTreeUpgradeCount(5,"EscapeConstructorBlueprintReady",0)==0,"49 team structures unlocked blueprint");
        CompletedBuildings[3]=30;
        SCVGrowth_UpdateConstructor(5,20);
        Check(TechTreeUpgradeCount(5,"EscapeConstructorBlueprintReady",0)==1 &&
              !Building.Markers.Contains("EscapeConstructorBlueprintBuff"),"Retroactively upgraded an existing structure");
        ProgressUnit=new unit { Owner=5, Type="Bunker2" };
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(ProgressUnit.Markers.Contains("EscapeConstructorBlueprintBuff"),"New building did not receive blueprint");
        Actor=new unit { Owner=5, Type="SCV2" };
        Target=ProgressUnit;
        SCVGrowth_StructureGearPurchased(false,true);
        Check(gv_scvStructureGearPrice[5]==0,"An unsuccessful upgrade raised the price");
        Actor.Markers.Add("EscapeStructureGearReceipt");
        SCVGrowth_StructureGearPurchased(false,true);
        SCVGrowth_StructureGearPurchased(false,true);
        Check(gv_scvStructureGearPrice[5]==300 && gv_scvStructureGearPrice[6]==0,"A purchase raised the cost more than once or leaked to another player");
        Actor.Markers.Add("EscapeStructureGearReceipt");
        SCVGrowth_StructureGearPurchased(false,true);
        Check(gv_scvStructureGearPrice[5]==450,"The second purchase did not compound its price");
        SCVGrowth_DecayStructureGearPrice(5);
        Check(gv_scvStructureGearPrice[5]==410,"A minute did not remove 40 from the next price");
        for(int i=0;i<6;i++) SCVGrowth_DecayStructureGearPrice(5);
        Check(gv_scvStructureGearPrice[5]==200,"Structure gear price did not stop at 200");
        ProgressUnit.Markers.Add("EscapeStructureGearLevel");
        Actor=ProgressUnit;
        SCVGrowth_EngineerOwnerChanged(false,true);
        Check(!Actor.Markers.Contains("EscapeStructureGearLevel"),"Transferred building retained the old owner's gear");
        Actor=new unit { Owner=5, Type="Bunker2", Life=200 };
        Actor.Markers.Add("EscapeConstructorDormant");
        SCVGrowth_ConstructorAmplifyHeal(false,true);
        Check(Actor.Life==200,"Unresearched emergency maintenance amplified a heal");
        libNtve_gf_SetUpgradeLevelForPlayer(5,"EscapeConstructorEmergencyRepair",1);
        SCVGrowth_ConstructorAmplifyHeal(false,true);
        Check(Actor.Life==210,"Emergency maintenance exceeded maximum life or failed to amplify");
        Building.Markers.Add("EscapeConstructorVerdict");
        SCVGrowth_UpdateConstructor(5,0);
        Check(Building.Markers.Contains("EscapeConstructorLastStand") && Building.PromiseDuration==5 &&
              !Building.Markers.Contains("EscapeConstructorVerdict"),"Half-health insurance did not resolve to a 5-second last stand");
        Building=new unit { Owner=6, Type="Bunker2", Life=105 };
        Building.Markers.Add("EscapeConstructorVerdict");
        SCVGrowth_UpdateConstructor(6,0);
        Check(Building.Markers.Contains("EscapeConstructorLastStand") && !Building.Markers.Contains("EscapeConstructorVerdict")
              && !Building.Markers.Contains("EscapeConstructorInsurance"),"Transfer to a non-constructor stranded a pending insurance verdict");
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVChipElectricLearned",1);
        Building=new unit { Owner=6, Type="EngineeringBay2" };
        var electricWorkers=new unitgroup { First=new unit { Owner=6 } };
        SCVGrowth_UpdateElectric(6,14,electricWorkers);
        Check(Building.Markers.Count==0,"Electric territory unlocked below 15");
        SCVGrowth_UpdateElectric(6,15,electricWorkers);
        Check(Building.Markers.Contains("EscapeElectricDefense") && !Building.Markers.Contains("EscapeElectricOffline"),"Covered building did not gain armor");
        SCVGrowth_UpdateElectric(6,20,electricWorkers);
        Check(!Building.Markers.Contains("EscapeElectricDefense") && Building.Markers.Contains("EscapeElectricDefenseElite") &&
              Building.Markers.Contains("EscapeElectricResearch"),"Late electric bonuses stacked incorrectly or did not unlock");
        DamageSource=Building; Actor=new unit { Owner=3 };
        SCVGrowth_ElectricOnHit(false,true);
        Check(!Actor.Markers.Contains("EscapeElectricFreeze"),"Allied target was frozen");
        Actor.Owner=2; Actor.Type="Hero";
        SCVGrowth_ElectricOnHit(false,true);
        Check(!Actor.Markers.Contains("EscapeElectricFreeze"),"Heroic target was frozen");
        Actor.Type="SCV2";
        SCVGrowth_ElectricOnHit(false,true);
        Check(Actor.Markers.Contains("EscapeElectricFreeze"),"Eligible enemy was not frozen");
        SCVGrowth_ElectricBuilding(Building,false,true,true,false);
        SCVGrowth_ElectricBuilding(Building,false,false,true,false);
        Check(UnitBehaviorCount(Building,"EscapeElectricOffline")==1 &&
              UnitBehaviorCount(Building,"EscapeElectricArmorPenalty")==0,"Unpowered building retained its commands without Scepter");
        SCVGrowth_ElectricBuilding(Building,false,false,true,true);
        Check(UnitBehaviorCount(Building,"EscapeElectricOffline")==0 &&
              UnitBehaviorCount(Building,"EscapeElectricArmorPenalty")==1,"Electric Scepter did not preserve the armor penalty while restoring commands");
        SCVGrowth_ElectricBuilding(Building,false,true,true,true);
        Check(UnitBehaviorCount(Building,"EscapeElectricArmorPenalty")==0,"Electric armor penalty remained after returning in range");
        Check(!Building.Markers.Contains("EscapeElectricOffline") && !Building.Markers.Contains("EscapeElectricDefenseElite"),
              "An unpowered building within range should remain operational without bonus armor");
        SCVGrowth_UpdateElectric(6,0,new unitgroup());
        Check(Building.Markers.Contains("EscapeElectricOffline") && !Building.Markers.Contains("EscapeElectricDefenseElite"),"No worker left stale territorial armor");
        Actor=new unit { Owner=6, Type="Bunker2" }; Command="EscapeElectricToggle";
        SCVGrowth_ElectricControl(false,true);
        Command="EscapeElectricMark"; Target=new unit { Owner=3, Type="Bunker2" };
        SCVGrowth_ElectricControl(false,true);
        Check(Target.Markers.Count==0,"Manual control marked another player's structure");
        Target=Building;
        SCVGrowth_ElectricControl(false,true);
        SCVGrowth_UpdateElectric(6,20,electricWorkers);
        Check(Building.Markers.Contains("EscapeElectricDefenseElite"),"Manual mark did not power an in-range building");
        SCVGrowth_ElectricControl(false,true);
        SCVGrowth_UpdateElectric(6,20,electricWorkers);
        Check(!Building.Markers.Contains("EscapeElectricDefenseElite") && !Building.Markers.Contains("EscapeElectricOffline"),
              "Clearing a manual mark should remove armor without shutting down an in-range building");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVChipUrgentLearned",1);
        Building=new unit { Owner=1, Type="Bunker2" };
        var urgentWorkers=new unitgroup { First=new unit { Owner=1 } };
        CompletedBuildings[1]=3; SCVGrowth_UpdateUrgent(1,urgentWorkers);
        Check(urgentWorkers.First.Markers.Contains("EscapeUrgentBuildBoost"),"Urgent boost inactive at exactly three buildings");
        CompletedBuildings[1]=4; SCVGrowth_UpdateUrgent(1,urgentWorkers);
        Check(!urgentWorkers.First.Markers.Contains("EscapeUrgentBuildBoost"),"Urgent boost persisted at four buildings");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeScepter",1);
        CompletedBuildings[1]=5; SCVGrowth_UpdateUrgent(1,urgentWorkers);
        Check(urgentWorkers.First.Markers.Contains("EscapeUrgentBuildBoost"),"Urgent Scepter did not extend the boost to five buildings");
        CompletedBuildings[1]=6; SCVGrowth_UpdateUrgent(1,urgentWorkers);
        Check(!urgentWorkers.First.Markers.Contains("EscapeUrgentBuildBoost"),"Urgent Scepter boost persisted at six buildings");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeScepter",0);
        CompletedBuildings[1]=4;
        Actor=new unit { Owner=1, Type="Bunker2" }; Command="EscapeUrgentMark"; Target=Building;
        SCVGrowth_UrgentControl(false,true);
        Command="EscapeUrgentTransfer"; Target=new unit { Owner=2, Type="Bunker2" };
        SCVGrowth_UrgentControl(false,true);
        Check(Building.Owner==1 && Building.Markers.Contains("EscapeUrgentTransferMark"),"Enemy transfer consumed the mark");
        Target.Owner=3;
        SCVGrowth_UrgentControl(false,true);
        Check(Building.Owner==3 && !Building.Markers.Contains("EscapeUrgentTransferMark"),"Transfer did not clear the one-use mark");
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeSCVChipMinerLearned",1);
        Actor=new unit { Owner=3, Type="EscapeMinerExtractor", Energy=900 };
        Command="EscapeMinerInvest";
        SCVGrowth_UpdateChip(3,19); SCVGrowth_MinerControl(false,true);
        Check(Actor.Energy==900,"Investment was usable before level 20");
        SCVGrowth_UpdateChip(3,20); SCVGrowth_MinerControl(false,true);
        Check(Actor.Energy==1000,"Investment exceeded capacity");
        SCVGrowth_RecordDamage(false,true);
        Check(Actor.Energy==500,"Unshielded damage did not halve extractor reserve");
        Command="EscapeMinerHarvest"; SCVGrowth_MinerControl(false,true); SCVGrowth_MinerControl(false,true);
        Check(Actor.Energy==0 && Minerals[3]==500,"Harvest could claim the same energy twice");
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeScepter",1);
        Actor.Energy=1000;
        SCVGrowth_RecordDamage(false,true);
        Check(Actor.Energy==900,"Source Scepter failed to reduce extractor loss to 10%");
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeScepter",0);
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVChipWantedLearned",1);
        Actor=new unit { Type="EscapePlunderMinerals" };
        int balance=Minerals[1];
        SCVGrowth_WantedPickup(false,true);
        SCVGrowth_WantedPickup(false,true);
        Check(Actor.Dead && Minerals[1]==balance+100,"A tracked pickup could be awarded twice");
        gv_scvMinerTime=0;
        SCVGrowth_UpdateWanted(1,20,new unitgroup { First=Worker });
        Check(Minerals[1]==(balance+100)+(balance+100)/5,"Wanted periodic minerals did not equal 20 percent");
        balance=Minerals[1];
        Actor=new unit { Owner=0, Type="EscapePlunderRich" };
        SCVGrowth_WantedPickup(false,true);
        SCVGrowth_WantedPickup(false,true);
        Check(Actor.Dead && Minerals[1]==balance+800,"Wanted rich mineral payout was lost or duplicated");
        var thor=new unit { Owner=6, Type="EscapeMechanicalThor" };
        Check(!SCVGrowth_ThorHasPilot(thor),"Driverless Thor was operational");
        Cargo=new unit { Owner=2 };
        Check(!SCVGrowth_ThorHasPilot(thor),"Foreign worker could operate the Thor");
        Cargo.Owner=6;
        Check(SCVGrowth_ThorHasPilot(thor),"Matching SCV pilot was not accepted");
        var breaker=new unit { Owner=6, Type="EscapeSiegeBreaker" };
        Cargo=null;
        Check(!SCVGrowth_BreakerBombard(breaker,800),"Driverless breaker fired");
        Cargo=new unit { Owner=5 };
        Check(!SCVGrowth_BreakerBombard(breaker,800),"Foreign pilot could fire the breaker");
        Cargo.Owner=6;
        Check(!SCVGrowth_BreakerBombard(breaker,100) && !SCVGrowth_BreakerBombard(breaker,1500),
              "Breaker fired outside the verified range");
        Check(SCVGrowth_BreakerBombard(breaker,800) && BreakerShots==1,"Driven siege breaker failed to bombard");
        breaker.Type="EscapeBreakerMobile";
        Check(!SCVGrowth_BreakerBombard(breaker,800) && BreakerShots==1,"Mobile breaker could bombard");
        Check(SCVGrowth_ThorPower(1150,true,0)==1200 && SCVGrowth_ThorPower(15,false,0)==5
              && SCVGrowth_ThorPower(5,false,0)==0 && SCVGrowth_ThorPower(1450,true,1)==1500,
              "Thor charging or depletion crossed the researched energy bounds");
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVChipMechanicalLearned",1);
        Pylon=new unit { Owner=6, Type="EscapeThorPylon", Energy=60 };
        SCVGrowth_UpdateMechanical(6,19);
        Check(TechTreeUpgradeCount(6,"EscapeMechanicalPylonCount",0)==1 &&
              TechTreeUpgradeCount(6,"EscapeMechanicalOverclockReady",0)==0,"Charged pylon count or mechanical level gate is wrong");
        Pylon.Energy=0;
        SCVGrowth_UpdateMechanical(6,20);
        Check(TechTreeUpgradeCount(6,"EscapeMechanicalPylonCount",0)==0 &&
              TechTreeUpgradeCount(6,"EscapeMechanicalOverclockReady",0)==1,"Exhausted pylon kept its bonus or overclock failed to unlock");
        Pylon.Energy=60;
        SCVGrowth_UpdateMechanical(6,20);
        Check(TechTreeUpgradeCount(6,"EscapeMechanicalPylonCount",0)==1,"Recharged pylon did not restore its bonus");
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeMechanicalAdvancedRetrofit",1);
        SCVGrowth_UpdateMechanical(6,20);
        Check(TechTreeUpgradeCount(6,"EscapeMechanicalPylonCount",0)==0 &&
              TechTreeUpgradeCount(5,"EscapeMechanicalBaseCount",0)==0,"Advanced retrofit kept pylon scaling or leaked to another player");
        Actor=new unit { Owner=6, Type="Bunker2" };
        Target=new unit { Owner=5, Type="Bunker2" };
        int salvageMinerals=Minerals[6], salvageGas=Gas[6];
        SCVGrowth_MechanicalSalvage(false,true);
        Check(!Target.Dead && Minerals[6]==salvageMinerals,"Salvage accepted another player's building");
        Target.Owner=6;
        SCVGrowth_MechanicalSalvage(false,true);
        SCVGrowth_MechanicalSalvage(false,true);
        Check(Target.Dead && Minerals[6]==salvageMinerals+150 && Gas[6]==salvageGas+15,"Salvage payout was not exactly one 75-percent refund");
        Actor=new unit { Owner=1, Type="Bunker2" };
        Target=new unit { Owner=3 };
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVChipUrgentLearned",1);
        SCVGrowth_UpdateChip(1,19);
        SCVGrowth_UrgentGrant(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeUrgentGrantSpent",0)==0,"Grant unlocked before level 20");
        SCVGrowth_UpdateChip(1,20);
        SCVGrowth_UrgentGrant(false,true);
        Check(TechTreeUpgradeCount(1,"EscapeUrgentGrantSpent",0)==0,"Target without advanced talent spent the grant");
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeSCVAdvancedLearned",1);
        Minerals[1]=3999;
        SCVGrowth_UrgentGrant(false,true);
        Check(TechTreeUpgradeCount(3,"EscapeScepter",0)==0 && Minerals[1]==3999,"Unaffordable grant mutated state");
        Minerals[1]=9000;
        SCVGrowth_UrgentGrant(false,true);
        SCVGrowth_UrgentGrant(false,true);
        Check(TechTreeUpgradeCount(3,"EscapeScepter",0)==1 && Minerals[1]==5000,"Grant did not consume exactly one use and 4000 minerals");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeAmplifierReady",1);
        libNtve_gf_SetUpgradeLevelForPlayer(5,"EscapeAmplifierReady",1);
        ProgressUnit=new unit { Owner=4, Type="Bunker2" };
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeAmplifierReady",0)==1,"Unrelated construction spent the amplifier assembly");
        ProgressUnit.Type="EscapeAmplifier";
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeAmplifierReady",0)==0 && TechTreeUpgradeCount(5,"EscapeAmplifierReady",0)==1,
              "Amplifier completion failed to consume exactly its owner's assembly");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeAmplifier2Ready",1);
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeAmplifier3Ready",1);
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeAmplifierReady",1);
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeAmplifierReady",0)==1,"A repeated completion spent the next assembly");
        ProgressUnit=new unit { Owner=4, Type="EscapeAmplifier2" };
        SCVGrowth_ConstructorBuildingCompleted(false,true);
        Check(TechTreeUpgradeCount(4,"EscapeAmplifier2Ready",0)==0 && TechTreeUpgradeCount(4,"EscapeAmplifier3Ready",0)==1,
              "Tier-II completion spent a different tier's assembly");
        Pool=new unit { Owner=1, Type="EscapeBountyPool", Energy=499 };
        Killer=new unit { Owner=1 };
        Actor=new unit { Owner=3 };
        SCVGrowth_PoolKill(false,true);
        Check(Pool.Energy==499,"Allied kills generated pool energy");
        Actor.Owner=2;
        SCVGrowth_PoolKill(false,true);
        Check(Pool.Energy==500,"Pool energy exceeded its cap or ignored enemy supply");
        balance=Minerals[1]; Actor=Pool;
        SCVGrowth_PoolHarvest(false,true); SCVGrowth_PoolHarvest(false,true);
        Check(Pool.Energy==0 && Minerals[1]==balance+1500,"Pool payout duplicated or used an incorrect conversion rate");
        Actor=new unit { Owner=3 };
        SCVGrowth_PrototypeDrop(false,true);
        Check(DroppedPart==null,"Allied kills generated parts");
        Actor.Owner=2;
        SCVGrowth_PrototypeDrop(false,true);
        Check(DroppedPart!=null && DroppedPart.Owner==0,"Enemy kill did not drop one neutral part");
        SCVGrowth_CollectDrops(new unit { Owner=3 },"EscapePrototypePartA",c_playerPropTerrazine,1);
        SCVGrowth_CollectDrops(new unit { Owner=1 },"EscapePrototypePartA",c_playerPropTerrazine,1);
        Check(PartsA[3]==1 && PartsA[1]==0 && PartsB[3]==0,"Pickup was duplicated or credited the wrong resource");
        StarArrays[1]=1; StarArrays[3]=2; StarArrays[2]=9;
        SCVGrowth_UpdateStarArrayCost(1);
        Check(TechTreeUpgradeCount(1,"EscapeStarArrayGas",0)==3,"Star-array gas price counted an enemy structure");
        StarArrays[3]=0; SCVGrowth_UpdateStarArrayCost(1);
        Check(TechTreeUpgradeCount(1,"EscapeStarArrayGas",0)==1,"Star-array price did not fall after allied losses");
        Actor=new unit { Owner=4 };
        ScanPickup=new unit { Owner=0, Type="EscapePlunderMinerals" };
        SCVGrowth_ResourceScan(false,true);
        Check(Pings==0,"A worker without the talent could scan");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeSCVResourceScanLearned",1);
        SCVGrowth_ResourceScan(false,true);
        Check(Pings==1 && RevealDuration==10,"Scan did not ping and reveal a pickup for ten seconds");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeScepter",1);
        SCVGrowth_ResourceScan(false,true);
        Check(Pings==2 && RevealDuration==30,"Scepter did not extend the resource reveal");
        Check(SCVGrowth_CatfishStacks(1,5,21)==0 && SCVGrowth_CatfishStacks(2,2,21)==2
              && SCVGrowth_CatfishStacks(3,2,21)==8,"Catfish stages incorrectly convert team structure count");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeSCVHawthorneLearned",1);
        Check(SCVGrowth_ConstructionTalentTier(4,"Hawthorne")==1 && SCVGrowth_ConstructionTalentTier(5,"Hawthorne")==0,
              "Construction talent learning leaked to another player");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeHawthorneTier2",1);
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeHawthorneTier3",1);
        Check(SCVGrowth_ConstructionTalentTier(4,"Hawthorne")==3,"Tier III did not replace previous tiers");
        DamageSource=new unit { Owner=5 }; Actor=new unit { Owner=2 };
        libNtve_gf_SetUpgradeLevelForPlayer(5,"EscapeSCVBeamLearned",1);
        DamageEffect="EscapeBeamBase";
        for(int i=0;i<7;i++) SCVGrowth_BeamHit(false,true);
        Check(WarmBeam==3 && FullBeam==1,"Beam ramp did not use 3 base, 3 warm, and 1 full hit");
        Actor=new unit { Owner=2 };
        SCVGrowth_BeamHit(false,true);
        Check(WarmBeam==3 && FullBeam==1 && gv_scvBeamTicks[5]==1,"Retargeting did not reset beam ramp");
        var shell=new unit { Owner=7, Type="HotSNoxious", Shields=3 };
        SCVGrowth_ErodeHeavyShell(shell,false);
        Check(shell.Shields==0 && !shell.Markers.Contains("EscapeHeavyShellArmorLoss"),"Breaking the shell also reduced armor on the same hit");
        SCVGrowth_ErodeHeavyShell(shell,false);
        Check(shell.Markers.Contains("EscapeHeavyShellArmorLoss"),"Laser did not reduce armor after the shell broke");
        var heroicShell=new unit { Owner=7, Type="Brutalisk", Shields=6 };
        SCVGrowth_ErodeHeavyShell(heroicShell,false);
        SCVGrowth_ErodeHeavyShell(heroicShell,true);
        Check(heroicShell.Shields==0.5,"Laser and Breaker must erode heroic shells by different amounts");
        SCVGrowth_ErodeHeavyShell(heroicShell,false);
        SCVGrowth_ErodeHeavyShell(heroicShell,false);
        Check(!heroicShell.Markers.Contains("EscapeHeavyShellArmorLoss"),"Laser reduced heroic armor");
        shell.Owner=2; shell.Shields=10;
        SCVGrowth_ErodeHeavyShell(shell,true);
        Check(shell.Shields==10,"Shell erosion touched an ordinary player's shield");
        Actor=new unit { Owner=7, Type="HotSNoxious", Shields=14 };
        Command="EscapeInfernoErosion";
        Actor.Markers.Add(Command);
        SCVGrowth_InfernoErosion(false,true);
        Check(Actor.Shields==4 && !Actor.Markers.Contains(Command),"Inferno did not consume its trigger marker and erode ten points");
        SCVGrowth_InfernoErosion(false,true);
        Check(Actor.Shields==4,"Inferno applied the same marker twice");
        Actor=new unit { Owner=7, Type="Brutalisk", Shields=4 };
        Actor.Markers.Add(Command);
        SCVGrowth_InfernoErosion(false,true);
        Check(Actor.Shields==3,"Inferno applied the ordinary erosion rate to a hero");
        DamageSource=new unit { Owner=1, Type="MissileTurret2" };
        Actor=new unit { Owner=7, Life=100 };
        ScatterEnemyCount=2;
        SCVGrowth_ScatterDamage(false,true);
        Check(Actor.Life==100.5 && LastCircleRadius==12,"Scatter damage did not split across two nearby air targets");
        ScatterEnemyCount=0;
        SCVGrowth_ScatterDamage(false,true);
        Check(Actor.Life==100.5,"Scatter damage with no candidates changed the previously settled hit");
        Actor.Dead=true;
        Actor.Life=0;
        ScatterEnemyCount=2;
        SCVGrowth_ScatterDamage(false,true);
        Check(Actor.Dead && Actor.Life==0,"Scatter damage compensated a dead target");
        ScatterEnemyCount=0;
        DamageEffect="EscapeBeamWarmBonus";
        SCVGrowth_BeamHit(false,true);
        Check(gv_scvBeamTicks[5]==1,"Beam bonus re-entered the base-hit trigger");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVBrokenWindowsLearned",1);
        libNtve_gf_SetUpgradeLevelForPlayer(3,"EscapeSCVBrokenWindowsLearned",1);
        Actor=new unit { Owner=3 };
        SCVGrowth_BrokenWindowsDeath(false,true);
        Check(gv_scvWindowLosses[1]==1 && gv_scvWindowBequests[1]==1 && gv_scvWindowLosses[3]==0,
              "Allied death did not award each applicable window bonus exactly once");
        Actor.Owner=2;
        SCVGrowth_BrokenWindowsDeath(false,true);
        Check(gv_scvWindowLosses[1]==1 && gv_scvWindowBequests[1]==1,"Enemy death granted a window bonus");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVWarriorLearned",1);
        gv_scvWarriorKills[1]=100;
        gv_scvWarriorKills[3]=199;
        gv_scvWarriorKills[2]=300;
        SCVGrowth_UpdateChip(1,20);
        Check(TechTreeUpgradeCount(1,"EscapeWarriorReward",0)==0,"Warrior counted enemy kills toward the team threshold");
        gv_scvWarriorKills[3]=200;
        SCVGrowth_UpdateChip(1,20);
        Check(TechTreeUpgradeCount(1,"EscapeWarriorReward",0)==1,"Warrior failed to unlock at 100 personal and 300 team kills");
        var bridge=new unit { Life=42 };
        Check(SCVGrowth_BridgeEligible(bridge,1),"Bridge did not activate at exactly 20%");
        bridge.Life=43;
        Check(!SCVGrowth_BridgeEligible(bridge,1) && SCVGrowth_BridgeEligible(bridge,2) &&
              SCVGrowth_BridgeEligible(bridge,3),"Bridge confused tier thresholds");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeSCVBridgeLearned",1);
        var allyBridge=new unit { Owner=3 };
        gv_scvBridgeWorker[1]=bridge;
        gv_scvBridgePartnerOwner1[1]=3;
        gv_scvBridgePartner1[1]=allyBridge;
        gv_scvBridgeWorker[3]=allyBridge;
        gv_scvBridgePartnerOwner1[3]=1;
        gv_scvBridgePartner1[3]=bridge;
        SCVGrowth_UpdateBridge(1,new unitgroup { First=new unit { Life=210 } });
        Check(gv_scvBridgePartner1[1]==null && BridgeRevocations==0,"A recovered worker removed its ally's active Bridge");
        SCVGrowth_ClearBridge(3);
        Check(BridgeRevocations==2,"The last Bridge ended without revoking both units' vision");
        bridge.Owner=1;
        var enemy=new unit { Owner=2 };
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeScepter",1);
        SCVGrowth_ReflectBridgeDamage(bridge,enemy,"Rifle",25);
        Check(ReflectedDamage==0,"Bridge reflected damage before tier three");
        libNtve_gf_SetUpgradeLevelForPlayer(1,"EscapeBridgeTier3",1);
        SCVGrowth_ReflectBridgeDamage(bridge,new unit { Owner=3 },"Rifle",25);
        SCVGrowth_ReflectBridgeDamage(bridge,enemy,"EscapeBridgeReflection",25);
        Check(ReflectedDamage==0,"Bridge reflected friendly or reflected damage");
        SCVGrowth_ReflectBridgeDamage(bridge,enemy,"Rifle",25);
        Check(ReflectedDamage==20,"Bridge did not reflect 80% of the incoming damage");
        Check(SCVGrowth_OnStrikePath(0,800,401) && !SCVGrowth_OnStrikePath(0,800,402)
            && !SCVGrowth_OnStrikePath(0,800,1000),"Nova strike did not stay within the dash corridor");
        SupplyWorker=new unit { Owner=6 };
        SupplyBox=new unit { Type="EscapeSupplyBox", Custom=2 };
        SupplyBox.Markers.Add("EscapeSupplyOpen");
        Actor=SupplyWorker; Command="EscapeSCVLongBlink";
        SCVGrowth_HeroCommand(false,true);
        Check(gv_scvSupplyLock[6]==0,"An untrained worker's command set the supply cooldown");
        libNtve_gf_SetUpgradeLevelForPlayer(6,"EscapeSCVLongBlinkLearned",1);
        SCVGrowth_HeroCommand(false,true);
        for(int i=0;i<59;i++) SCVGrowth_UpdateSupply();
        Check(SupplyReceiver==0 && SupplyBox.Custom==2,"A blink-locked worker consumed a supply draw");
        SCVGrowth_UpdateSupply();
        Check(SupplyReceiver==6 && SupplyBox.Custom==1 && gv_scvSupplyLock[6]==60,
              "Supply did not open after exactly 60 ticks or did not reapply the player cooldown");
        SupplyReceiver=0; SupplyWorker=new unit { Owner=5 };
        SCVGrowth_UpdateSupply();
        Check(SupplyReceiver==5 && SupplyBox.Dead,"Player A's loot cooldown blocked player B");
        SupplyBox=null; SupplyWorker=null;
        var caller=new unit { Owner=4, Type="SCV2" };
        var otherCaller=new unit { Owner=5, Type="SCV2" };
        Check(!SCVGrowth_StartHero(caller,false),"An untrained worker summoned Alarak");
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeSCVAlarakLearned",1);
        libNtve_gf_SetUpgradeLevelForPlayer(4,"EscapeSCVNovaLearned",1);
        libNtve_gf_SetUpgradeLevelForPlayer(5,"EscapeSCVNovaLearned",1);
        Check(SCVGrowth_StartHero(caller,false) && SCVGrowth_StartHero(otherCaller,true),"A summon blocked another player's hero");
        var alarak=gv_scvHero[4];
        var rear=new unit { Owner=7, Position=Point(-4,3) };
        var seam=new unit { Owner=7, Type="WaveAir", Position=Point(0,0) };
        var far=new unit { Owner=7, Type="WaveMassive", Position=Point(10,-3) };
        var outside=new unit { Owner=7, Position=Point(2,3.015625) };
        var tooFar=new unit { Owner=7, Position=Point(10.015625,0) };
        WaveTargets=new List<unit> { rear, seam, far, outside, tooFar };
        SCVGrowth_AlarakWave(alarak,800);
        Check(WaveWaits==13 && WaveHits.Count==3 && WaveHits[rear]==1 && WaveHits[seam]==1 && WaveHits[far]==1,
              "Wave lost a rectangle edge, hit a seam twice, or reached outside the footprint");
        Check(PointGetX(rear.Position)==8 && PointGetX(far.Position)==14 && PointGetX(seam.Position)==0,
              "Wave used the wrong displacement for rear, massive, or flying targets");
        Check(SCVGrowth_WavePushDistance(1,false)==11 && SCVGrowth_WavePushDistance(2,true)==6
              && SCVGrowth_WavePushDistance(3,false)==9 && SCVGrowth_WavePushDistance(4,false)==8,
              "Wave lost its near-strip displacement tiers");
        SCVGrowth_AlarakWave(alarak,800);
        Check(WaveHits[seam]==2,"One wave's hit ledger leaked into the next cast");
        var rotated=new unit { Owner=7, Type="SiegeTankSieged", Position=Point(-3,4) };
        WaveTargets=new List<unit> { rotated };
        SCVGrowth_AlarakWave(alarak,Point(0,8));
        Check(WaveHits.ContainsKey(rotated) && PointGetY(rotated.Position)==4,
              "Wave failed to rotate its footprint or displaced an entrenched target");
        WaveTargets=null;
        Check(caller.Transport==alarak && UnitBehaviorCount(caller,"EscapeHeroWorkerReserve")==1 &&
              !SCVGrowth_StartHero(caller,true),"One worker controlled two heroes");
        for(int i=0;i<89;i++) SCVGrowth_UpdateHero(4);
        Check(gv_scvHero[4]==alarak && !alarak.Dead,"Alarak expired before 90 seconds");
        SCVGrowth_UpdateHero(4);
        Check(alarak.Dead && caller.Transport==null && gv_scvAlarakCooldown[4]==150 && UnitBehaviorCount(caller,"EscapeHeroWorkerReserve")==0,
              "Alarak expiry did not restore the worker or preserve its cooldown");
        Actor=gv_scvHero[5]; Actor.XP=500; Command="EscapeNovaRecall";
        SCVGrowth_HeroCommand(false,true);
        Check(gv_scvNovaCooldown[5]==70 && gv_scvHero[5]==null && !SCVGrowth_StartHero(otherCaller,true),
              "Nova recall failed to start its reduced cooldown");
        for(int i=0;i<70;i++) SCVGrowth_UpdateHero(5);
        Check(SCVGrowth_StartHero(otherCaller,true) && gv_scvHero[5].XP==500 && gv_scvHero[4]==null,
              "Nova could not redeploy with her own experience");
        Actor=gv_scvHero[5]; UnitKill(Actor);
        SCVGrowth_HeroDeath(false,true);
        Check(gv_scvNovaCooldown[5]==280 && UnitBehaviorCount(otherCaller,"EscapeHeroWorkerReserve")==0,
              "Nova death must apply full cooldown and release the worker");
        Check(SCVGrowth_StartHero(caller,true),"Alarak cooldown incorrectly blocked Nova");
        caller.Owner=6;
        SCVGrowth_UpdateHero(4);
        Check(gv_scvHero[4]==null && UnitBehaviorCount(caller,"EscapeHeroWorkerReserve")==0,
              "Ownership change leaked the hero or stranded the worker");
        Check(SCVGrowth_IsNetworkProvider("SCV2",false,false) &&
            !SCVGrowth_IsNetworkProvider("EscapeRadarStation",false,false) &&
            SCVGrowth_IsNetworkProvider("EscapeRadarStation",true,false) &&
            SCVGrowth_IsNetworkProvider("EscapeRepairStation",true,true) &&
            !SCVGrowth_IsNetworkProvider("EscapeRepairStation",true,false),
            "Network provider eligibility did not distinguish own, allied, and upgraded sources");
        var networkSite=new unit { Owner=1, Type="Bunker2", UnderConstruction=true };
        CampfireCandidate=new unit { Owner=3, Type="SCV2", Position=400 };
        Check(SCVGrowth_NetworkPowered(networkSite,1,false) && LastCircleRadius==4,"Allied worker on the network boundary did not supply power");
        CampfireCandidate.Position=500;
        Check(!SCVGrowth_NetworkPowered(networkSite,1,true),"Network exceeded four range");
        CampfireCandidate.Position=400;
        CampfireCandidate.Transport=new unit();
        Check(!SCVGrowth_NetworkPowered(networkSite,1,true),"A loaded worker supplied power");
        CampfireCandidate=new unit { Owner=3, Type="CommandCenter2", Position=400 };
        Check(!SCVGrowth_NetworkPowered(networkSite,1,false) && SCVGrowth_NetworkPowered(networkSite,1,true),
              "Allied command center did not require Scepter");
        CampfireCandidate.UnderConstruction=true;
        Check(!SCVGrowth_NetworkPowered(networkSite,1,true),"Unfinished provider supplied power");
        CampfireCandidate=null;
        Actor=new unit { Type="EscapeDebugSpore" }; Worker=null; Command="EscapeDebugXP";
        SCVGrowth_DebugCommand(false,true);
        Check(Messages.Contains("1:EscapeDebug/NoSCV"),"Missing worker was not reported");
    }
'@
Add-Type -TypeDefinition ($harness + "`n" + $source + "`n}")
[GrowthHarness]::Run([int[]]$levels)
'PASS: SCV growth and debug Galaxy logic against mocked natives, including the 10-click level curve.'
