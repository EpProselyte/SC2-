$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$checks = 0
function Assert($condition, [string]$message) {
    if (!$condition) { throw $message }
    $script:checks++
}
function Catalog([string]$name) {
    $doc = New-Object System.Xml.XmlDocument
    $doc.Load((Join-Path $root "Base.SC2Data\GameData\$name.xml"))
    return ,$doc
}
$units = Catalog 'UnitData'
$actors = Catalog 'ActorData'
$repairActor = $actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeRepairStation' and @parent='SensorTower' and @unitName='EscapeRepairStation' and Model/@value='SensorTower']")
Assert ($repairActor -and $repairActor.SelectNodes("On[@Send='Create']").Count -eq 1 -and
        $repairActor.SelectSingleNode("On[@Terms='UnitConstruction.EscapeRepairStation.Start; !ScopeContains EscapeRepairStation' and @Send='Create']")) 'Repair Station must inherit its birth event and only create a unit actor during construction if none exists'
foreach ($pickup in @(
    @{ Id='EscapePrototypePartA'; Model='MineralField' },
    @{ Id='EscapePrototypePartB'; Model='VespeneGeyser' },
    @{ Id='EscapePlunderMinerals'; Model='MineralField' },
    @{ Id='EscapePlunderRich'; Model='MineralField' },
    @{ Id='EscapeSupplyBox'; Model='Factory' },
    @{ Id='EscapeEngineerDrone'; Model='AutoTurret' }
)) {
    Assert ($actors.SelectSingleNode("/Catalog/CActorUnit[@id='$($pickup.Id)' and @parent='GenericUnitStandardNoAutoSoundLinks' and @unitName='$($pickup.Id)' and Model/@value='$($pickup.Model)' and not(On[@Send='Create'])]")) "Actor for $($pickup.Id) must inherit the stock birth event without creating itself twice"
}
foreach ($nativeWarpId in 'Pylon','PhotonCannon') {
    Assert (!$actors.SelectSingleNode("/Catalog/CActorUnit[@id='$nativeWarpId' or @unitName='$nativeWarpId' or @id='Escape$nativeWarpId']") -and
            !$actors.SelectSingleNode("/Catalog/CActorModel[@id='${nativeWarpId}Build' or @id='Escape${nativeWarpId}Build']")) "$nativeWarpId must use the installed actor and progress chain without local overrides"
}
foreach ($warpActor in @(
    @{ Id='EscapeKhaydarinMonolith'; Base='PhotonCannon' }
)) {
    $actorId = $warpActor.Id
    $base = $warpActor.Base
    Assert ($actors.SelectSingleNode("/Catalog/CActorUnit[@id='$actorId' and @parent='ProtossBuildingEx' and Model/@value='$base' and BuildModel/@value='${base}Birth' and not(On[@Send='Create' and not(@Terms='UnitConstruction.$actorId.Start; !ScopeContains $actorId')])]/On[@Send='Create']") -and
            $actors.SelectSingleNode("/Catalog/CActorUnit[@id='$actorId']/On[@Terms='UnitConstruction.$actorId.Start; !ScopeContains ${actorId}Build' and @Send='Create ${actorId}Build']") -and
            $actors.SelectSingleNode("/Catalog/CActorModel[@id='${actorId}Build' and @parent='ProtossBuildingBuild' and Model/@value='${base}Build']")) "$actorId must use the native warp visual, without a second unit actor"
    $unitActor = $actors.SelectSingleNode("/Catalog/CActorUnit[@id='$actorId']")
    $finished = $unitActor.SelectNodes("On[@Terms='UnitConstruction.$actorId.Finish']")
    Assert ($finished.Count -eq 2 -and $finished[0].index -eq '5' -and $finished[0].Send -eq "ModelSwap $base" -and
            $finished[1].index -eq '6' -and $finished[1].Send -eq 'SetVisibility 1') "$actorId must reveal its finished model on the existing unit actor, without a second completion actor"
}
Assert ($actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeThorPylon' and @parent='GenericUnitStandardNoAutoSoundLinks' and @unitName='EscapeThorPylon' and Model/@value='Pylon']/On[@Terms='UnitBirth.EscapeThorPylon; !ScopeContains EscapeThorPylon' and @Send='Create']")) 'Thor Pylon must reuse the stock model without inheriting the playable Pylon actor'
Assert ($actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeBountyPool' and @parent='SpawningPool' and not(On[@Send='Create' and starts-with(@Terms,'UnitBirth')])]/On[@Terms='UnitConstruction.EscapeBountyPool.Start; !ScopeContains EscapeBountyPool' and @Send='Create']") -and
        $actors.SelectSingleNode("/Catalog/CActorModel[@id='EscapeBountyPoolBuild' and @parent='ZergBuildingBuild' and Model/@value='SpawningPoolBuild']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeBountyPool' and PlacementFootprint/@value='Footprint2x2']/BehaviorArray[@index='1' and @removed='1']")) 'Bounty pool must keep its own construction visual without double creation or inherited off-creep damage'
Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='EngineeringBay2' and Footprint/@value='Footprint2x2Contour' and PlacementFootprint/@value='Footprint2x2']/BehaviorArray[@Link='TerranBuildingBurnDown']")) 'Engineering Bay should use a matching placement mask without suppressing normal Terran damage'
Assert (!$actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeFlameTurretBuried']") -and
        $actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeFlameTurret']/On[@Terms='AbilMorph.*.Start; MorphTo EscapeFlameTurretBuried' and @Send='ModelSwap Invisible']") -and
        $actors.SelectSingleNode("/Catalog/CActorUnit[@id='EscapeFlameTurret']/On[@Terms='AbilMorph.*.Start; MorphTo EscapeFlameTurret' and @Send='ModelSwap EscapeFlameTurretModel']")) 'Flame turret morph must reuse its existing unit actor in both directions'
Assert ((Catalog 'WeaponData').SelectSingleNode("/Catalog/CWeaponLegacy[@id='EscapeWarpImmortalWeapon' and @parent='PhaseDisruptors' and Effect/@value='EscapeWarpImmortalSplash']")) 'Warp Immortal must inherit the stock weapon and retain its local splash effect'
$buttons = Catalog 'ButtonData'
$abilities = Catalog 'AbilData'
$upgrades = Catalog 'UpgradeData'
Assert ($upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EscapeScepter']/EffectArray[@Reference='Behavior,EscapeSurvivalHaste,Modification.StateFlags[Cloak]' and @Value='1']") -and
        $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EscapeScepter']/EffectArray[@Reference='Abil,TerranBuild2,InfoArray[Build26].Time' and @Value='1']")) 'Survival Scepter must cloak the escape and shorten only campfire construction'
$requirements = Catalog 'RequirementData'
$nodes = Catalog 'RequirementNodeData'
foreach ($node in $nodes.SelectNodes('/Catalog/CRequirementNot|/Catalog/CRequirementEq|/Catalog/CRequirementLT')) {
    $expectedSlots = if ($node.LocalName -eq 'CRequirementNot') { '0' } else { '0,1' }
    $slots = @($node.SelectNodes('OperandArray') | ForEach-Object { $_.GetAttribute('index') })
    Assert (($slots -join ',') -eq $expectedSlots) "Fixed-arity requirement $($node.id) must override the engine's existing operand slots"
}
$heroEffects = Catalog 'EffectData'
$heroValidators = Catalog 'ValidatorData'
$waveCommand = $abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeAlarakWave']")
Assert ($waveCommand.Effect.value -eq 'EscapeHeroPointTarget' -and
        $heroEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeAlarakWaveEffects'][EffectArray/@value='EscapeAlarakWaveGround' and EffectArray/@value='EscapeAlarakWaveAir']") -and
        !$heroEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeAlarakWaveLaunch']")) 'Alarak hit geometry must not depend on the cosmetic missile'
$novaLanding = $heroEffects.SelectSingleNode("/Catalog/CEffectSwitch[@id='EscapeNovaFuryBlink']")
foreach ($test in @(@(0.5,'0.2,-0.8,0'),@(0.51,'0.3,-1.2,0'),@(1,'0.3,-1.2,0'),@(1.01,'0.3,-1.7,0'),
                   @(1.5,'0.3,-1.7,0'),@(1.51,'0.4,-2.2,0'),@(2.5,'0.4,-2.2,0'),@(2.51,'0.4,-2.7,0'))) {
    $radius,$offset = $test
    $chosen = $novaLanding.CaseDefault.value
    foreach ($case in $novaLanding.SelectNodes('CaseArray')) {
        $rule = $heroValidators.SelectSingleNode("/Catalog/CValidatorUnitCompareField[@id='$($case.Validator)' and Field/@value='Radius' and Compare/@value='GT']")
        Assert $rule "Nova landing case $($case.Validator) is not a strict radius test"
        if ($radius -gt [double]$rule.Value.value) { $chosen = $case.Effect; break }
    }
    Assert ($heroEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='$chosen']/PeriodicOffsetArray[@value='$offset']")) "Wrong Nova landing offset at radius $radius"
}
$heroSorts = Catalog 'TargetSortData'
foreach ($hero in @('EscapeAlarak','EscapeNova')) {
    Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='$hero']/AbilArray[@Link='EscapeHeroTransport']")) "Missing cargo link on $hero"
}
Assert ($abilities.SelectSingleNode("/Catalog/CAbilTransport[@id='EscapeHeroTransport']/Flags[@index='CargoDeath' and @value='0']")) 'Hero death must eject, not kill, the SCV'
Assert ($heroEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeNovaFurySequence' and PeriodCount/@value='4' and ExpireEffect/@value='EscapeNovaFuryReturn']")) 'Nova must get four follow-up strikes and return to the anchor'
Assert ($heroEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeNovaFurySearch']/TargetSorts[SortArray[1]/@value='EscapeNovaFuryPriorHits' and SortArray[2]/@value='TSRandom']")) 'Fury must rank prior hits before breaking ties randomly'
Assert ($heroEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeNovaFurySearch' and not(WhichLocation) and LaunchLocation[@Effect='EscapeNovaFurySequence' and @Value='TargetPoint'] and ImpactLocation[@Effect='EscapeNovaFurySequence' and @Value='TargetPoint']]") -and
        $heroEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeNovaFuryHit']/ValidatorArray[@value='EscapeNovaFuryNotLarva']") -and
        $heroValidators.SelectSingleNode("/Catalog/CValidatorUnitType[@id='EscapeNovaFuryNotLarva' and Find/@value='0' and Value/@value='Larva' and not(Compare)]")) 'Fury must search from the original cast point and reject larvae'
Assert ($heroSorts.SelectSingleNode("/Catalog/CTargetSortBehaviorCount[@id='EscapeNovaFuryPriorHits']/Behavior[@value='EscapeNovaFuryTargeted']")) 'Fury must read the marker applied by its hits'
$mapEffects = $heroEffects
$mapBehaviors = Catalog 'BehaviorData'
$grenade = $abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeSCVGrenade']")
$grenadeCast = $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='$($grenade.Effect.value)']")
$grenadeLaunch = $mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='$($grenadeCast.EffectArray.value)']")
$grenadeDamage = $mapEffects.SelectSingleNode("/Catalog/CEffectDamage[@id='$($grenade.CursorEffect.value)']")
$pulse = $abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeSCVPulse']")
$pulseDamage = $mapEffects.SelectSingleNode("/Catalog/CEffectDamage[@id='$($pulse.CursorEffect.value)']")
$grenadeScepter = $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EscapeScepter']/EffectArray[@Reference='Effect,EscapeSCVGrenadeCast,EffectArray[0]' and @Operation='Set']")
foreach ($grenadeSkill in @(
    @{ Ability=$grenade; Gate='EscapeGrenadeKnown'; Learned='EscapeSCVGrenadeLearned' },
    @{ Ability=$pulse; Gate='EscapePulseCount'; Learned='EscapeSCVPulseLearned' }
)) {
    $abilityId = $grenadeSkill.Ability.id
    $gate = $grenadeSkill.Gate
    $command = $grenadeSkill.Ability.SelectSingleNode("CmdButtonArray[@index='Execute']")
    Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='SCV2' and AbilArray/@Link='$abilityId']/CardLayouts[not(@CardId)]/LayoutButtons[@AbilCmd='$abilityId,Execute' and @Face='$($command.DefaultButtonFace)']") -and
            $requirements.SelectSingleNode("/Catalog/CRequirement[@id='$($command.Requirements)' and NodeArray[@index='Show' and @Link='$gate'] and NodeArray[@index='Use' and @Link='$gate']]") -and
            $nodes.SelectSingleNode("/Catalog/CRequirementCountUpgrade[@id='$gate']/Count[@Link='$($grenadeSkill.Learned)' and @State='CompleteOnly']")) "$abilityId must unlock its native execution command after its talent is learned"
}
Assert ($grenadeLaunch.SelectSingleNode("ValidatorArray[@value='HasVision']") -and
        $grenadeLaunch.SelectSingleNode("Movers[@Link='PunisherGrenadesWeapon']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='$($grenadeLaunch.parent)' and ImpactEffect/@value='$($grenadeDamage.id)']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='$($grenadeScepter.Value)' and InitialEffect/@value='$($grenadeLaunch.id)' and ExpireEffect/@value='$($grenadeLaunch.id)' and PeriodCount/@value='1' and PeriodicPeriodArray/@value='0.5' and not(PeriodicEffectArray)]") -and
        $grenade.SelectSingleNode("Cost/Charge[@CountUse='1' and @CountStart='3' and @CountMax='3' and @TimeUse='30']")) 'Grenade must start with three charges and launch twice half a second apart only with Scepter'
Assert ($grenadeDamage.Amount.value -eq '20' -and
        $grenadeDamage.SearchFilters.value -eq '-;Self,Player,Ally,Air,Missile,Stasis,Dead,Hidden,Invulnerable' -and
        $grenadeDamage.SelectSingleNode("AreaArray[@Radius='1.5' and @Fraction='1']") -and
        $grenadeDamage.SelectSingleNode("SearchFlags[@index='ExtendByUnitRadius' and @value='1']") -and
        !$grenadeDamage.SelectSingleNode("AttributeBonus[@index='Structure']")) 'Ordinary grenades must not strike air or use the campaign structure bonus'
Assert ($pulseDamage.Amount.value -eq '100' -and
        $pulseDamage.SearchFilters.value -eq '-;Self,Player,Ally,Missile,Stasis,Dead,Hidden,Invulnerable' -and
        $pulseDamage.SelectSingleNode("AreaArray[1][@Radius='1.5' and @Fraction='1']") -and
        $pulseDamage.SelectSingleNode("AreaArray[2][@Radius='2.5' and @Fraction='0.6']") -and
        !$pulseDamage.SelectSingleNode("AreaArray[3]") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='$($pulse.Effect.value)' and ImpactEffect/@value='$($pulseDamage.id)' and ValidatorArray/@value='HasVision' and Movers/@Link='PunisherGrenadesWeapon']") -and
        $pulse.SelectSingleNode("Cost/Cooldown[@TimeUse='170']") -and
        $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EscapeScepter']/EffectArray[@Reference='Effect,EscapePulseDamage,Amount' and @Operation='Multiply' and @Value='1.5']") -and
        $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EscapeScepter']/EffectArray[@Reference='Abil,EscapeSCVPulse,Cost[0].Cooldown.TimeUse' and @Operation='Multiply' and @Value='1.5']")) 'Pulse grenade must keep both damage bands, air/ground filtering, and the Scepter damage/cooldown pair'
$flameRise = $abilities.SelectSingleNode("/Catalog/CAbilMorph[@id='EscapeFlameTurretRise']")
$flameSurface = $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeFlameTurret']")
$flameBuried = $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeFlameTurretBuried']")
Assert ($flameSurface.SelectSingleNode("Footprint[@value='Footprint2x2Contour']") -and
        $flameSurface.SelectSingleNode("PlacementFootprint[@value='Footprint2x2']") -and
        $flameBuried.parent -eq $flameSurface.id -and
        $flameBuried.SelectSingleNode("Footprint[@value='Footprint2x2Underground']") -and
        !$flameBuried.SelectSingleNode('PlacementFootprint') -and
        $flameBuried.SelectSingleNode("Collide[@index='Ground' and @value='0']")) 'Retracted tower must use the stock lowered-depot footprint without replacing the inherited building placement footprint'
Assert ($flameRise.SelectSingleNode("Flags[@index='IgnorePlacement' and @value='0']") -and
        $flameRise.SelectSingleNode("Flags[@index='MoveBlockers' and @value='1']") -and
        $flameRise.SelectSingleNode("InfoArray[@Unit='EscapeFlameTurret' and @CollideRange='0']")) 'Rise must validate replacement at the original base and delegate movable blockers to native morph'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='TerranBuild2']/InfoArray[@index='Build17' and @Unit='EscapeFlameTurret' and @Time='25']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='SCV2']/CardLayouts[@CardId='TBl1']/LayoutButtons[@AbilCmd='TerranBuild2,Build17' and @Row='1' and @Column='1']") -and
        $flameSurface.SelectSingleNode("CostResource[@index='Minerals' and @value='225']")) 'Only the surface tower may be built, in the existing slot at the existing cost and duration'
$flameSweep = $mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeFlameTurretSweep']")
Assert ($flameRise.SelectSingleNode("Flags[@index='AutoCastOn' and @value='1']") -and
        $flameRise.AutoCastRange.value -eq '4' -and $flameRise.AutoCastFilters.value -like 'Ground,Visible;*Ally,Neutral,Hover*' -and
        $flameRise.SelectSingleNode("InfoArray[@Unit='EscapeFlameTurret']/SectionArray[@index='Stats']/DurationArray[@value='0.6']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeFlameTurretBuried']/WeaponArray[@index='0' and @removed='1']")) 'Retracted tower must wait for a visible hostile ground unit before exposing its weapon'
Assert ($mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeFlameTurretIdle' and Period/@value='1' and PeriodicEffect/@value='EscapeFlameTurretRetractOrder']/BuffFlags[@index='DisableWhileUnderConstruction']") -and
        $abilities.SelectSingleNode("/Catalog/CAbilMorph[@id='EscapeFlameTurretRetract' and ValidatorArray/@value='EscapeFlameTurretNotAttacking']/InfoArray[@Unit='EscapeFlameTurretBuried']") -and
        $flameSweep.ExpireEffect.value -eq 'EscapeFlameTurretRenewIdle') 'Retraction must be construction-safe and gated by the attack state'
$flameOffsets = @($flameSweep.SelectNodes('PeriodicOffsetArray') | ForEach-Object value)
Assert ($flameOffsets.Count -eq 14 -and $flameOffsets[0] -eq '0.5,-0.5,0' -and $flameOffsets[-1] -eq '-0.5,-3.5,0' -and
        $flameSweep.PeriodicPeriodArray.value -eq '0.022' -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeFlameTurretSweepSearch']/AreaArray[@Radius='0.6' and @Effect='EscapeFlameTurretDamage']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectDamage[@id='EscapeFlameTurretDamage' and ValidatorArray/@value='noMarkers' and not(AreaArray)]")) 'Flame bursts must sweep forward without repeating damage at overlapping sample points'
$movers = Catalog 'MoverData'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeShadowSeek' and ExcludeArray/@Value='Source' and ImpactLocation/@Value='SourceUnitOrPoint']/AreaArray[@MaxCount='1' and @Radius='8']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeShadowBounce']/ImpactEffect[@value='EscapeShadowEnhancedImpact']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeShadowChainDelay' and Duration/@value='0.25']/FinalEffect[@value='EscapeShadowSeek']")) 'Shadow cannon must seek one more target from each impact, not fan out from the first'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeTorrentHomingSeek' and ExcludeArray/@Value='Target']/AreaArray[@MaxCount='2']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeTorrentRocketVolley' and WhichLocation/@Value='TargetPoint' and PeriodCount/@value='8']") -and
        $movers.SelectSingleNode("/Catalog/CMoverMissile[@id='EscapeTorrentBallistic']/MotionPhases[@Driver='Ballistic' and @Gravity='50']")) 'Torrent variants must use distinct paths and targeting'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeRepulsorPulse' and PeriodCount/@value='10' and PeriodicPeriodArray/@value='0.04']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeRepulsorPulse2' and @parent='EscapeRepulsorPulse']/PeriodCount[@value='30']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeRepulsorPulse3' and @parent='EscapeRepulsorPulse']/PeriodCount[@value='100']")) 'Repulsors must apply successive force pulses instead of a single impulse'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='ProtossBuild' and FlagArray[@index='PeonMaintained' and @value='0'] and InfoArray[@index='Build2' and @Unit='Pylon' and @Time='25'] and InfoArray[@index='Build8' and @Unit='PhotonCannon' and @Time='40' and Button/@Requirements='']/Charge[@CountStart='5' and @CountMax='5' and @CountUse='1' and @TimeUse='60']]") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='Pylon']/CostResource[@index='Minerals' and @value='200']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='PhotonCannon']/CostResource[@index='Minerals' and @value='225']")) 'Pylon and Cannon must retain their build time, cost and charge limits while using stock unit IDs'
$warpBuild = $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='ProtossBuild']")
Assert (!$warpBuild.SelectSingleNode('InfoArray[@removed]') -and
        ((@($units.SelectNodes("/Catalog/CUnit[@id='SCV2']/CardLayouts/LayoutButtons[starts-with(@AbilCmd,'ProtossBuild,')]/@AbilCmd") | ForEach-Object Value | Sort-Object) -join ',') -eq 'ProtossBuild,Build2,ProtossBuild,Build25,ProtossBuild,Build8')) 'The SCV card must expose only the three supported native warp commands without invalid catalog removals'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectApplyBehavior[@id='EscapeStarArrayPrime' and ValidatorArray/@value='EscapeStarArraySevenTargets']")) 'Star Array must start a bounce only at the seven-target threshold'
Assert ($mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeStarArrayBounceDelay' and Duration/@value='0.6' and ExpireEffect/@value='EscapeStarArrayBounceSearch']")) 'Star Array must stagger hits'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeStarArrayBounceSearch' and not(WhichLocation) and LaunchLocation/@Value='SourceUnitOrPoint' and ImpactLocation/@Value='SourceUnitOrPoint' and ExcludeArray/@Value='Source']/AreaArray[@MaxCount='1' and @Radius='7']")) 'Each bounce must pick one new neighbor centered on the last hit'
Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='EscapeThorPylon']/BehaviorArray[@Link='EscapeThorActiveField']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorPowerSource[@id='EscapeThorActiveField' and PowerLink/@value='PowerSource' and Radius/@value='6' and not(DisableValidatorArray)]") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeThorPylonDrain' and Period/@value='1' and PeriodicEffect/@value='EscapeThorPylonTick']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeThorPylonTick' and EffectArray[1]/@value='EscapeThorPylonSpendEnergy' and EffectArray[2]/@value='EscapeThorPylonDisableField']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectRemoveBehavior[@id='EscapeThorPylonDisableField' and WhichUnit/@Value='Source' and BehaviorLink/@value='EscapeThorActiveField' and ValidatorArray/@value='EscapeThorPylonSourceEmpty']") -and
        $heroValidators.SelectSingleNode("/Catalog/CValidatorUnitCompareVital[@id='EscapeThorPylonSourceEmpty' and WhichUnit/@Value='Source']/@parent[.='EscapeThorPylonIsEmpty']") -and
        $heroValidators.SelectSingleNode("/Catalog/CValidatorUnitCompareVital[@id='EscapeThorPylonIsEmpty' and Compare/@value='LE' and Vital/@value='Energy']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeThorPylonRestore' and ValidatorArray/@value='EscapeThorPylonIsEmpty' and EffectArray[1]/@value='EscapeThorPylonRefillEnergy' and EffectArray[2]/@value='EscapeThorPylonEnableField']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectApplyBehavior[@id='EscapeThorPylonEnableField' and WhichUnit/@Value='Target' and Behavior/@value='EscapeThorActiveField']")) 'Thor pylons must lose power when their drain reaches zero and restore it only after recharge'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeColossusFirePatch' and WhichLocation/@Value='TargetPoint' and PeriodCount/@value='10' and PeriodicPeriodArray/@value='0.5' and PeriodicEffectArray/@value='EscapeColossusFireDamage']")) 'Colossus fire must stay at the impact point and tick after the weapon hit'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectDamage[@id='EscapeColossusFireDamage' and starts-with(SearchFilters/@value,'Enemy,Ground;')]/AreaArray")) 'Colossus fire must damage nearby hostile ground units only'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilMorph[@id='EscapeBreakerUnsiege']/InfoArray[@Unit='EscapeBreakerMobile']") -and
        $abilities.SelectSingleNode("/Catalog/CAbilMorph[@id='EscapeBreakerSiege']/InfoArray[@Unit='EscapeSiegeBreaker']")) 'Breaker must deploy and pack up without becoming a stock tank'
Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='Bunker2']/CardLayouts/LayoutButtons[@AbilCmd='attack,Execute' and @Row='0' and @Column='4']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='Bunker2']/CardLayouts/LayoutButtons[@AbilCmd='AttackRedirect,Execute']")) 'Both bunker and garrison must retain targeting controls'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeStormTowerPulse']/AreaArray[@Effect='EscapeStormTowerAfflict']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeStormTowerExposure' and Duration/@value='0.6665' and Period/@value='0.571' and PeriodicEffect/@value='EscapeStormTowerDamage']")) 'Storm tower must apply a timed status to each target'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeConstructorRetrofit' and Range/@value='20' and Cost/Resource[@index='Minerals' and @value='350'] and Cost/Cooldown[@Location='Player' and @TimeUse='180']]")) 'Blueprint retrofit must share the original price, range and player cooldown'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeStructureGearStaff' and @parent='EscapeStructureGear' and Cost/Resource[@index='Minerals' and @value='1000']]")) 'Scepter gear must bypass the dynamic price'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='EscapeChipEngineeringResearch']/InfoArray[@Upgrade='EscapeThorEnergyResearch' and Charge/@CountMax='5']")) 'Thor energy research must be limited to five purchases'
foreach ($reload in @('EscapeTorrentReload','EscapeTorrentHomingReload','EscapeTorrentRocketReload')) {
    Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='$reload']/Flags[@index='AutoCastOn' and @value='1']")) "$reload must start with paid automatic loading enabled"
}
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='EscapeTorrentLightReload' and @parent='EscapeTorrentReload']/CmdButtonArray[@Requirements='EscapeTorrentReload16']")) 'Light reload must inherit autocast but use its own magazine cap'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeTorrentMissile']/AmmoUnit[@value='EscapeTorrentProjectile']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeTorrentProjectile']/BehaviorArray[@Link='EscapeTorrentProjectileLifetime']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeTorrentProjectileLifetime' and Duration/@value='5' and ExpireEffect/@value='Suicide']")) 'Only the native Torrent projectile should carry the five-second expiry'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectCreatePersistent[@id='EscapeThorBarrageArray' and PeriodCount/@value='8']/PeriodicEffectArray[@value='EscapeThorBarrageMissile']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeThorBarrageMissile']/ImpactEffect[@value='EscapeThorBarrageImpact']") -and
        !$mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeThorBarrageMissile']/LaunchEffect")) 'Thor airstrike must damage on impact, not launch'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeThorDroneRepair' and @parent='MedivacHeal']/AutoCastValidatorArray[@value='EscapeThorDroneNeedsHeal']") -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeThorDrone' and PlaneArray[@index='Air' and @value='1']]/BehaviorArray[@Link='EscapeThorDroneLifetime']")) 'Thor drone must fly and prioritize injured friendlies instead of pulsing an area'
$droneValidators = Catalog 'ValidatorData'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectTarget[@id='EscapeThorDeployDrone']/Effect[@value='EscapeThorDroneCreate']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectCreateUnit[@id='EscapeThorDroneCreate' and ValidatorArray/@value='TargetIsPathable' and SpawnUnit/@value='EscapeThorDrone']/SpawnEffect[@value='EscapeThorDroneStartFlight']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeThorDroneStartFlight'][EffectArray/@value='MakePrecursor' and EffectArray/@value='EscapeThorDroneLaunch']")) 'Invalid positions must not spawn a drone; valid orders must start its lifetime before flight'
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectLaunchMissile[@id='EscapeThorDroneLaunch' and PlaceholderUnit/@value='EscapeThorDrone' and not(ImpactEffect)]/FinishEffect[@value='EscapeThorDroneHandoff']") -and
        $mapEffects.SelectNodes("/Catalog/CEffectCreateUnit[SpawnUnit/@value='EscapeThorDrone']").Count -eq 1 -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeThorDroneLifetime' and Duration/@value='30' and TimeScaleSource/@Value='Global']/ExpireEffect[@value='Suicide']")) 'A late finish must not spawn or restart a drone'
Assert ($droneValidators.SelectSingleNode("/Catalog/CValidatorCombine[@id='EscapeThorDroneCanLand'][CombineArray/@value='CasterNotDead' and CombineArray/@value='TargetIsPathable' and CombineArray/@value='EscapeThorDroneTargetAlive' and CombineArray/@value='EscapeThorDroneHasLifetime']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSwitch[@id='EscapeThorDroneHandoff' and CaseDefault/@value='EscapeThorDroneAbort']/CaseArray[@Validator='EscapeThorDroneCanLand' and @Effect='RemovePrecursor']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectApplyBehavior[@id='EscapeThorDroneAbort']/Behavior[@value='EscapeThorDroneAborted']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeThorDroneAborted' and Duration/@value='0.0625']/ExpireEffect[@value='Suicide']")) 'Failed handoffs must clean up rather than enable the placeholder'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='EscapeActiveTrackingResearch']/InfoArray[@Time='100' and Resource[@index='Minerals' and @value='300'] and Resource[@index='Vespene' and @value='5']]")) 'Active Tracking research cost or time does not match the reference'
Assert ($mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeBunkerTrackingAlly' and Duration/@value='5' and MaxStackCount/@value='10' and MaxStackCountPerCaster/@value='1']")) 'Tracking refresh must not double-stack a single bunker'
Assert ($abilities.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='EscapeSCVSuperStim' and Effect/@value='EscapeSCVSuperStimEffects']/Cost[Charge/@CountMax='3' and Charge/@TimeUse='145' and Cooldown/@TimeUse='20']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeSCVSuperStimEffects'][EffectArray/@value='EscapeSCVSuperStimApply' and EffectArray/@value='EscapeSCVSuperStimHeal']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectModifyUnit[@id='EscapeSCVSuperStimHeal' and ImpactUnit/@Value='Caster']/VitalArray[@index='Life' and @Change='1']")) 'Super Stim must instantly heal its caster without changing the existing buff or costs'
$strings = @{}
foreach ($line in Get-Content (Join-Path $root 'zhCN.SC2Data\LocalizedData\GameStrings.txt') -Encoding UTF8) {
    if ($line -match '^([^=]+)=(.*)$') {
        Assert (!$strings.ContainsKey($Matches[1])) "Duplicate localized key $($Matches[1])"
        $strings[$Matches[1]] = $Matches[2]
    }
}
foreach ($unit in $units.Catalog.CUnit) {
    $id = $unit.GetAttribute('id')
    if (!$id.EndsWith('2') -or $id.StartsWith('Escape')) { continue }
    $base = $id.Substring(0,$id.Length-1)
    $actor = $actors.SelectSingleNode("/Catalog/CActorUnit[@id='$id']")
    Assert ($actor -and $actor.GetAttribute('parent') -eq $base) "Missing stock actor inheritance for $id"
    Assert ($actor.GetAttribute('unitName') -eq $id -and $actor.Model.value -eq $base) "Incorrect stock model for $id"
    Assert ($actor.SelectSingleNode("On[@Terms='UnitBirth.$id' and @Send='Create']")) "Missing birth creation event for $id"
    Assert ($actor.SelectSingleNode("On[@Terms='UnitConstruction.$id.Start' and @Send='Create']")) "Missing construction actor for $id"
    Assert ($actor.SelectNodes('HighlightTooltip').Count -eq 1) "Duplicate unit tooltip for $id"
    foreach ($field in @('Model','BuildModel','PlacementModel','PortraitModel')) {
        Assert ($actor.SelectSingleNode($field)) "Missing $field for $id"
    }
    if ($unit.SelectSingleNode('Attributes[@index="Structure" and @value="1"]')) {
        Assert ($actor.BuildModel.value -eq 'Invisible') "Finished mesh can render during $id construction"
        Assert ($actor.SelectSingleNode("On[@Terms='UnitConstruction.$id.Start' and @Send='Create ${base}Build']")) "Missing stock construction animation for $id"
    }
}
$armory = $units.SelectSingleNode('/Catalog/CUnit[@id="Armory2"]')
$main = $armory.SelectSingleNode('CardLayouts[not(@CardId)]')
Assert ($units.SelectNodes('//LayoutButtons[@Face="EquipmentDisplayMenu"]').Count -eq 0) 'Old equipment shortcut remains'
Assert (!$buttons.SelectSingleNode('/Catalog/CButton[@id="EquipmentDisplayMenu"]')) 'Old equipment button remains'
Assert ($units.SelectSingleNode('/Catalog/CUnit[@id="SCV2"]/CardLayouts[@CardId="TBl1"]/LayoutButtons[@Face="Armory2" and @AbilCmd="TerranBuild2,Build14" and @Row="1" and @Column="4"]')) 'SCV cannot build the existing armory at the original position'
Assert ($abilities.SelectSingleNode('/Catalog/CAbilBuild[@id="TerranBuild2"]/InfoArray[@index="Build14" and @Unit="Armory2" and @Time="30"]')) 'Basic build command does not create the existing equipment armory'
$scv = $units.SelectSingleNode('/Catalog/CUnit[@id="SCV2"]')
foreach ($retrofit in @(@('TBl1','TerranBuild2','Build6','MissileTurret2','EscapeMissileRetrofit'),
                        @('TBl1','EscapeHeavyBuild','Build1','EscapeHeatLaser','EscapeInfernoRetrofit'))) {
    $card,$build,$cmd,$unitId,$abilId = $retrofit
    Assert ($scv.SelectSingleNode("CardLayouts[@CardId='$card']/LayoutButtons[@AbilCmd='$build,$cmd']") -and
            $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='$build']/InfoArray[@index='$cmd' and @Unit='$unitId']") -and
            $units.SelectSingleNode("/Catalog/CUnit[@id='$unitId'][AbilArray/@Link='$abilId']/CardLayouts/LayoutButtons[@AbilCmd='$abilId,Execute']")) "Retrofit $abilId is not reachable from the worker and building cards"
}
Assert ($mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeColdLaserNearby' and ExcludeArray/@Value='Target']/AreaArray[@Effect='EscapeColdLaserSecondary']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectSet[@id='EscapeColdLaserSecondary']/EffectArray[@value='EscapeColdLaserChill']")) 'Cold laser splash must chill neighbors without hitting the primary target twice'
$growthSource = Get-Content (Join-Path $root 'SCVGrowth.galaxy') -Raw
Assert ($growthSource -notmatch '"(?:MineralCrystal|PalletMinerals)"') 'Resource scans must not query campaign-only pickup types'
foreach ($pickupId in 'EscapePlunderMinerals','EscapePlunderRich') {
    Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='$pickupId']") -and
            $growthSource.Contains("SCVGrowth_RevealResourceKind(scv, `"$pickupId`", duration)") -and
            $growthSource.Contains("SCVGrowth_AttractMinerals(u, `"$pickupId`",")) "$pickupId must remain detectable and attractable"
}
$declaredGrowthFunctions = @{}
$lateGrowthCalls = @(
    foreach ($line in ($growthSource -split '\r?\n')) {
        if ($line -match '^\w+ (SCVGrowth_\w+)\(') { $declaredGrowthFunctions[$Matches[1]] = $true }
        foreach ($call in [regex]::Matches($line, '\b(SCVGrowth_\w+)\(')) {
            if (!$declaredGrowthFunctions.ContainsKey($call.Groups[1].Value)) { $call.Groups[1].Value }
        }
    }
)
Assert (!$lateGrowthCalls) "Galaxy helpers referenced before declaration: $lateGrowthCalls"
$scvAbilities = @($scv.SelectNodes('AbilArray[@Link]'))
Assert ($scvAbilities.Count -le 31 -and !($scvAbilities | Group-Object Link | Where-Object Count -gt 1)) 'SCV2 exceeds the native ability limit or has duplicate slots'
Assert ($armory.SelectNodes('AbilArray[@Link]').Count -le 31 -and $armory.SelectSingleNode("AbilArray[@Link='EquipmentWornDisplay']")) 'Armory2 must fit the native ability limit with grouped worn displays'
Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='EscapeHeatLaser' and @parent='AutoTurret' and not(AbilArray[@Link='BuildInProgress'])]/CardLayouts/LayoutButtons[@AbilCmd='BuildInProgress,Cancel']")) 'Heat laser must use only the inherited construction ability'
Assert ((Catalog 'ButtonData').SelectSingleNode("/Catalog/CButton[@id='EscapeDebugXP']/Icon[@value='Assets\Textures\btn-ability-zerg-transfusion-color.dds']")) 'Debug XP must use the stock Queen Transfusion icon'
$learningCounts = @{ '0004'=7; '0005'=6; '0009'=6; '0006'=6; '0007'=7; '0010'=10 }
$mainWorkerCard = $scv.SelectSingleNode('CardLayouts[not(@CardId)]')
$entryGates = @{ '0004'='EscapeCombatChoiceAvailable'; '0005'='EscapeDefenseChoiceAvailable'; '0009'='EscapeSupportChoiceAvailable'; '0006'='EscapeEngineeringChoiceAvailable'; '0007'='EscapeAdvancedChoiceAvailable'; '0010'='EscapeChipChoiceOpen' }
foreach ($page in $entryGates.Keys) {
    $gate = $entryGates[$page]
    Assert ($mainWorkerCard.SelectSingleNode("LayoutButtons[@Type='Submenu' and @SubmenuCardId='$page' and @Row='1' and @Column='0' and @Requirements='$gate']")) "Missing state-gated worker selector for $page"
}
Assert ($mainWorkerCard.SelectNodes("LayoutButtons[@Row='1' and @Column='4' and @Type='Passive' and starts-with(@Face,'EscapeChip')]").Count -eq 10 -and
        !$mainWorkerCard.SelectSingleNode("LayoutButtons[@Row='1' and @Column='4' and @Type!='Passive']")) 'The last slot of the second row must show chip information, not a competing active ability'
$debugSpore = $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeDebugSpore']")
Assert (!$debugSpore.HasAttribute('parent') -and $debugSpore.SelectNodes('CardLayouts').Count -eq 3 -and
        $debugSpore.SelectNodes('CardLayouts[not(@CardId)]/LayoutButtons').Count -eq 4 -and
        (@($debugSpore.SelectNodes("CardLayouts[not(@CardId)]/LayoutButtons[@Type='AbilCmd']") | ForEach-Object AbilCmd) -join ',') -eq 'EscapeDebugResources,Execute,EscapeDebugXP,Execute,EscapeDebugSupply,Execute' -and
        $debugSpore.SelectSingleNode("CardLayouts[not(@CardId)]/LayoutButtons[@SubmenuCardId='0101']") -and
        $debugSpore.SelectNodes("CardLayouts[@CardId]/LayoutButtons[@Type='AbilCmd']").Count -eq 20 -and
        $debugSpore.SelectNodes("AbilArray[not(starts-with(@Link,'EscapeSpawn'))]").Count -eq 3) 'Debug spore must retain its three original commands and the new monster submenu'
Assert ($buttons.SelectSingleNode("/Catalog/CButton[@id='EscapeDebugSupply' and not(@parent)]/Icon[@value='Assets\Textures\btn-building-terran-supplydepot.dds']")) 'Debug supply must not inherit the Scepter button appearance'
foreach ($cardId in $learningCounts.Keys) {
    $card = $scv.SelectSingleNode("CardLayouts[@CardId='$cardId']")
    $choices = @($card.SelectNodes("LayoutButtons[starts-with(@AbilCmd,'EscapeTalentChoices')]") | Where-Object {
        $id,$command = $_.AbilCmd.Split(',')
        $abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='$id']/InfoArray[@index='$command' and starts-with(@Upgrade,'EscapeChosen')]")
    })
    Assert ($choices.Count -eq $learningCounts[$cardId]) "Missing choices on $cardId"
    Assert ($scv.SelectSingleNode("CardLayouts/LayoutButtons[@SubmenuCardId='$cardId']")) "No entry to $cardId"
    Assert ($card.SelectSingleNode("LayoutButtons[@Type='CancelSubmenu']")) "No way back from $cardId"
    Assert (!($choices | Group-Object { "$($_.Row),$($_.Column)" } | Where-Object Count -gt 1)) "Overlapping choices on $cardId"
    Assert (!($choices | Group-Object AbilCmd | Where-Object Count -gt 1)) "Duplicate choice commands on $cardId"
    foreach ($choice in $choices) {
        $id,$index = $choice.AbilCmd.Split(',')
        $info = $abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='$id']/InfoArray[@index='$index']")
        $command = $info.Button
        $req = $requirements.SelectSingleNode("/Catalog/CRequirement[@id='$($command.Requirements)']")
        $zeroBased = [int]($index.Substring(8)) - 1
        $skill = $info.Upgrade.Substring(12)
        Assert ($command -and $choice.Face -eq $command.DefaultButtonFace -and
                $scv.SelectSingleNode("AbilArray[@Link='$id']") -and $req.SelectSingleNode("NodeArray[@index='Use']") -and
                $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='$($info.Upgrade)']") -and
                $growthSource.Contains("AbilityCommand(`"$id`", $zeroBased), c_unitAbilStageExecute") -and
                $growthSource.Contains("AbilityCommand(`"$id`", $zeroBased)) { return `"$skill`"; }")) "Broken learning chain for $id,$index"
    }
    foreach ($placement in @(
        @{ Size=1; Units=@('EscapeCampfire','EscapeElectricTrap') },
        @{ Size=2; Units=@('EscapeSentryGun','EscapeSiegedTank','EscapeRepairStation','EscapeArmorPack','EscapeMinerExtractor','EscapeMechanicalThor','EscapeWeaponsLab','EscapeAmplifier','EscapeHeatLaser','EscapeColdLaser','EscapeBountyPool') },
        @{ Size=3; Units=@('EscapeRadarStation') }
    )) {
        $footprint = "Footprint$($placement.Size)x$($placement.Size)"
        foreach ($buildingId in $placement.Units) {
            Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='$buildingId']/PlacementFootprint[@value='$footprint']")) "$buildingId must use an explicit $footprint placement mask instead of its parent's unrelated mask"
        }
    }
}
foreach ($cardId in 'TBl1','TBl2','0011') {
    $card = $scv.SelectSingleNode("CardLayouts[@CardId='$cardId']")
    Assert ($card.SelectSingleNode("LayoutButtons[@Type='CancelSubmenu']") -and
            $scv.SelectSingleNode("CardLayouts/LayoutButtons[@SubmenuCardId='$cardId']")) "Broken build card navigation: $cardId"
    foreach ($button in $card.SelectNodes("LayoutButtons[@Type='AbilCmd']")) {
        $id,$command = $button.AbilCmd.Split(',')
        $ability = $abilities.SelectSingleNode("/Catalog/*[@id='$id']")
        Assert ($ability -and $scv.SelectSingleNode("AbilArray[@Link='$id']")) "Missing build card ability $id"
        if ($command -match '^(Build|Train)\d+$') {
            $info = $ability.SelectSingleNode("InfoArray[@index='$command']")
            Assert ($info -and $units.SelectSingleNode("/Catalog/CUnit[@id='$($info.Unit)']")) "No local construction target for $id,$command"
        }
    }
}
Assert ($scv.SelectSingleNode("CardLayouts/LayoutButtons[@Face='Halt2' and @AbilCmd='TerranBuild2,Halt']")) 'Halt must not use a numeric build command index'
foreach ($build in @(
    @{ Unit='EscapeKhaydarinMonolith'; Ability='ProtossBuild'; Command='Build25'; Column=1; Time=80; Unlock='EscapeKhaydarinUnlocked' },
    @{ Unit='EscapeRepairStation'; Ability='TerranBuild2'; Command='Build24'; Column=2; Time=25; Unlock='EscapeRepairStationUnlocked' }
)) {
    $info = $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='$($build.Ability)']/InfoArray[@index='$($build.Command)' and @Unit='$($build.Unit)' and @Time='$($build.Time)']")
    $req = $requirements.SelectSingleNode("/Catalog/CRequirement[@id='$($info.Button.Requirements)']/NodeArray[@index='Use']")
    Assert ($info -and $scv.SelectSingleNode("CardLayouts[@CardId='TBl2']/LayoutButtons[@AbilCmd='$($build.Ability),$($build.Command)' and @Row='0' and @Column='$($build.Column)']") -and
            $nodes.SelectSingleNode("/Catalog/CRequirementCountUpgrade[@id='$($req.Link)']/Count[@Link='$($build.Unlock)' and @State='CompleteOnly']") -and
            $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='$($build.Unlock)']")) "$($build.Unit) must be reachable on the advanced build card through its XP unlock, not an Engineering Bay"
}
$monolithWeapon = (Catalog 'WeaponData').SelectSingleNode("/Catalog/CWeaponLegacy[@id='EscapeKhaydarinWeapon']")
Assert ($units.SelectNodes("/Catalog/CUnit[@id='EscapeKhaydarinMonolith']/WeaponArray").Count -eq 1 -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeKhaydarinMonolith']/WeaponArray[@Link='EscapeKhaydarinWeapon']") -and
        $monolithWeapon.TargetFilters.value -eq 'Visible;Missile,Stasis,Dead,Hidden,Invulnerable' -and
        $monolithWeapon.Range.value -eq '10' -and $monolithWeapon.Period.value -eq '3' -and $monolithWeapon.DamagePoint.value -eq '1' -and
        $monolithWeapon.SelectSingleNode("Options[@index='ContinuousScan' and @value='1']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectDamage[@id='$($monolithWeapon.DisplayEffect.value)' and Amount/@value='50']/AttributeBonus[@index='Armored' and @value='35']")) 'Monolith must scan with one weapon at the original range, timing, and damage'
$beam = $mapEffects.SelectSingleNode("/Catalog/CEffectSwitch[@id='$($monolithWeapon.Effect.value)']")
$beamCases = @($beam.SelectNodes('CaseArray'))
Assert ($beamCases.Count -eq 2 -and !$beam.SelectSingleNode('CaseDefault')) 'Only the two base Monolith branches may execute'
$filters = $monolithWeapon.TargetFilters.value.Split(';')
foreach ($plane in 'Air','Ground') {
    foreach ($maxLife in 79.99,80,80.01) {
        $tags = @('Visible','Enemy',$plane)
        $permitted = !($filters[0].Split(',') | Where-Object { $_ -notin $tags }) -and
                     !($filters[1].Split(',') | Where-Object { $_ -in $tags })
        $matched = @(
            foreach ($case in $beamCases) {
                $validator = $heroValidators.SelectSingleNode("/Catalog/CValidatorUnitCompareVital[@id='$($case.Validator)' and WhichUnit/@Value='Target' and Vital/@value='Life' and Type/@value='Maximum']")
                Assert ($validator -and $validator.Value.value -eq '80' -and $validator.Compare.value -in 'GT','LE') "Invalid Monolith target-life predicate: $($case.Validator)"
                $threshold = [decimal]$validator.Value.value
                if (($validator.Compare.value -eq 'GT' -and $maxLife -gt $threshold) -or
                    ($validator.Compare.value -eq 'LE' -and $maxLife -le $threshold)) { $case }
            }
        )
        $expected = if ($maxLife -le 80) { 'EscapeKhaydarinLowBeam' } else { 'EscapeKhaydarinHighBeam' }
        Assert ($permitted -and $matched.Count -eq 1 -and $matched[0].Effect -eq $expected) "Monolith must resolve exactly one branch against $plane at $maxLife maximum life"
        $damageLinks = $mapEffects.SelectNodes("/Catalog/CEffectSet[@id='$expected']/EffectArray")
        Assert ($damageLinks.Count -eq 1 -and $damageLinks[0].value -eq $monolithWeapon.DisplayEffect.value) "Monolith $expected must deal the displayed damage exactly once"
    }
}
Assert ($units.SelectSingleNode("/Catalog/CUnit[@id='EscapeRepairStation']/BehaviorArray[@Link='EscapeRepairStationAura']") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeRepairStationAura' and Period/@value='5' and PeriodicEffect/@value='EscapeRepairStationSearch']/BuffFlags[@index='DisableWhileUnderConstruction' and @value='1']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectEnumArea[@id='EscapeRepairStationSearch' and SearchFilters/@value='Mechanical;Self,Neutral,Enemy,Missile,Stasis,Dead,Hidden']/AreaArray[@Radius='4' and @Effect='EscapeRepairStationApply']") -and
        $mapEffects.SelectSingleNode("/Catalog/CEffectApplyBehavior[@id='EscapeRepairStationApply' and Behavior/@value='EscapeRepairStationHealing' and not(ValidatorArray)]") -and
        $mapBehaviors.SelectSingleNode("/Catalog/CBehaviorBuff[@id='EscapeRepairStationHealing' and Duration/@value='11' and MaxStackCountPerCaster/@value='1']/Modification/VitalRegenArray[@index='Life' and @value='1']")) 'Repair pulses must accept own/allied mechanical units and buildings except the caster, without the campaign-only Zerg validator'
foreach ($chain in $abilities.SelectNodes('/Catalog/CAbilBuild|/Catalog/CAbilResearch')) {
    $duplicates = $chain.SelectNodes('InfoArray[@index]') | Group-Object index | Where-Object Count -gt 1
    Assert (!$duplicates) "Duplicate commands in $($chain.id): $($duplicates.Name)"
}
foreach ($id in 'EscapeAmplifier','EscapeAmplifier2','EscapeAmplifier3') {
    Assert ($actors.SelectSingleNode("/Catalog/CActorUnit[@id='$id']/On[@Terms='UnitBirth.$id' and @Send='Create']")) "Missing actor for $id"
}
$prototypeCard = $scv.SelectSingleNode('CardLayouts[@CardId="0011"]')
Assert ($prototypeCard.SelectNodes('LayoutButtons[@Type="AbilCmd"]').Count -eq 9) 'Prototype card does not provide nine deployable variants'
$prototypeResearch = $abilities.SelectSingleNode('/Catalog/CAbilResearch[@id="EscapePrototypeAssembly"]')
Assert (!$prototypeResearch.SelectSingleNode('CmdButtonArray') -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='EscapeWeaponsLab' and @parent='EngineeringBay']/AbilArray[@index='2' and @Link='EscapePrototypeAssembly']") -and
        !$units.SelectSingleNode("/Catalog/CUnit[@id='EscapeWeaponsLab']/CardLayouts/LayoutButtons[@AbilCmd='EscapePrototypeAssembly,Cancel']")) 'Prototype assembly must replace the stock research ability and leave native queue cancellation inherited'
$assemblyCosts = @{
    EscapeAmplifier = '2,1'; EscapeAmplifier2 = '2,3'; EscapeAmplifier3 = '4,5'
    EscapeTorrent = '1,2'; EscapeTorrent2 = '5,6'; EscapeTorrent3 = '8,9'
    EscapeRepulsor = '3,4'; EscapeRepulsor2 = '6,7'; EscapeRepulsor3 = '9,9'
}
foreach ($button in $prototypeCard.SelectNodes('LayoutButtons[@Type="AbilCmd"]')) {
    $build = $button.AbilCmd.Split(',')[1]
    $prototype = $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='TerranBuild2']/InfoArray[@index='$build']").Unit
    $assembly = $prototypeResearch.SelectSingleNode("InfoArray[@Upgrade='${prototype}Ready']")
    Assert ($assembly -and
        $units.SelectSingleNode("/Catalog/CUnit[@id='$prototype']") -and
        $actors.SelectSingleNode("/Catalog/CActorUnit[@id='$prototype']")) "Prototype $prototype has no assembly or buildable unit"
    $costA = $assembly.SelectSingleNode('Resource[@index="Terrazine"]').value
    $costB = $assembly.SelectSingleNode('Resource[@index="Custom"]').value
    Assert ("$costA,$costB" -eq $assemblyCosts[$prototype] -and !$assembly.SelectSingleNode('Resource[@index="Vespene"]')) "Wrong shared assembly resource cost for $prototype"
}
$chipButtons = $scv.SelectNodes('CardLayouts[@CardId="0010"]/LayoutButtons[starts-with(@AbilCmd,"EscapeTalentChoices")]')
Assert ($chipButtons.Count -eq 10) 'Initial chip card does not expose all ten choices'
$chipSlots = @{}
$referenceChipSlots = @{ EscapeChipFortitude='0,0'; EscapeChipSurvival='0,1'; EscapeChipMiner='0,2'; EscapeChipReckless='0,3'; EscapeChipWanted='0,4'; EscapeChipMechanical='1,0'; EscapeChipEngineer='1,1'; EscapeChipConstructor='1,2'; EscapeChipElectric='1,3'; EscapeChipUrgent='1,4' }
foreach ($button in $chipButtons) {
    $slot = "$($button.Row),$($button.Column)"
    Assert (!$chipSlots.ContainsKey($slot)) "Two initial chips would occupy $slot"
    Assert ($slot -eq $referenceChipSlots[$button.Face]) "Wrong reference position for $($button.Face)"
    $chipSlots[$slot] = $true
    $id,$command = $button.AbilCmd.Split(',')
    Assert ($scv.SelectSingleNode("AbilArray[@Link='$id']") -and
        $abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='$id']/InfoArray[@index='$command']/Button[@Requirements='EscapeChipChoiceOpen']")) "Chip at $slot is missing its command or mutually exclusive requirement"
}
foreach ($build in $scv.SelectNodes('CardLayouts[starts-with(@CardId,"TBl")]/LayoutButtons[starts-with(@AbilCmd,"TerranBuild2,Build")]')) {
    $command = $build.GetAttribute('AbilCmd').Split(',')[1]
    $info = $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='TerranBuild2']/InfoArray[@index='$command']")
    Assert ($info -and $units.SelectSingleNode("/Catalog/CUnit[@id='$($info.Unit)']")) "$command has no buildable destination unit"
}
foreach ($build in $scv.SelectNodes('CardLayouts[starts-with(@CardId,"TBl")]/LayoutButtons[starts-with(@AbilCmd,"EscapeHeavyBuild,Build")]')) {
    $command = $build.GetAttribute('AbilCmd').Split(',')[1]
    $info = $abilities.SelectSingleNode("/Catalog/CAbilBuild[@id='EscapeHeavyBuild']/InfoArray[@index='$command']")
    Assert ($info -and $units.SelectSingleNode("/Catalog/CUnit[@id='$($info.Unit)']")) "$command has no buildable unit"
}
foreach ($warp in $scv.SelectNodes('CardLayouts[@CardId="TBl2"]/LayoutButtons[starts-with(@AbilCmd,"EscapeDefenseWarp,Train")]')) {
    $command = $warp.AbilCmd.Split(',')[1]
    $info = $abilities.SelectSingleNode("/Catalog/CAbilWarpTrain[@id='EscapeDefenseWarp']/InfoArray[@index='$command']")
    Assert ($info -and $units.SelectSingleNode("/Catalog/CUnit[@id='$($info.Unit)']/Speed[@value='0']")) "$command does not warp a stationary defense unit"
}
Assert ($nodes.SelectSingleNode('/Catalog/CRequirementCountUnit[@id="EscapeCompletedEngineeringBay"]/Count[@Link="EngineeringBay2" and @State="CompleteOnly"]')) 'Turrets are gated by the wrong engineering bay'
$campfireBuild = $abilities.SelectSingleNode('/Catalog/CAbilBuild[@id="TerranBuild2"]/InfoArray[@Unit="EscapeCampfire"]')
$campfireRules = $requirements.SelectSingleNode("/Catalog/CRequirement[@id='$($campfireBuild.Button.Requirements)']")
Assert ($campfireRules.SelectSingleNode('NodeArray[@index="Show" and @Link="EscapeSurvivalCount"]') -and
        $campfireRules.SelectSingleNode('NodeArray[@index="Use" and @Link="EscapeNoCampfire"]')) 'Campfire must require the survival chip and limit the build queue'
$campfireCooldown = $campfireBuild.SelectSingleNode('Cooldown[@Location="Player"]')
$campfireIncrease = $upgrades.SelectSingleNode('/Catalog/CUpgrade[@id="EscapeCampfireBuildHistory"]/EffectArray[@Reference="Abil,TerranBuild2,InfoArray[Build26].Cooldown.TimeUse"]')
Assert ($campfireCooldown.TimeUse -eq '40' -and [int]$campfireCooldown.TimeUse + 2 * [int]$campfireIncrease.Value -eq 50) 'Campfire construction cooldown does not grow from 40 to 50 seconds after two completions'
$armorPack = $units.SelectSingleNode('/Catalog/CUnit[@id="EscapeArmorPack"]')
$supply = $abilities.SelectSingleNode('/Catalog/CAbilEffectTarget[@id="EscapeArmorSupply"]/Cost/Vital[@index="Energy"]')
Assert ([int]$armorPack.EnergyStart.value / [int]$supply.value -eq 5) 'Armor pack does not start with five supplies'
$behavior = Catalog 'BehaviorData'
$promise = $behavior.SelectSingleNode('/Catalog/CBehaviorBuff[@id="EscapeFortitudeFatalGuard"]/DamageResponse[@Fatal="1" and @Handled="EscapeFortitudeInvoke"]')
$validator = (Catalog 'ValidatorData').SelectSingleNode('/Catalog/CValidatorUnitCompareBehaviorCount[@id="EscapeFortitudeCanPromise"]')
Assert ($promise -and $validator.Compare.value -eq 'LT' -and $validator.Value.value -eq '1' -and $validator.Behavior.value -eq 'EscapeFortitudeSpent') 'Fatal promise can rearm on the same SCV'
Assert ($armory.SelectNodes('CardLayouts').Count -eq 1 -and !$armory.SelectSingleNode('AbilArray[@Link="ArmoryResearch"]')) 'Old armory upgrades remain'
Assert (!$buttons.SelectSingleNode('/Catalog/CButton[@id="ArmoryResearchMenu"]')) 'Old research menu button remains'
for ($i=1; $i -le 12; $i++) {
    $id = '{0:D2}' -f $i
    $entry = $main.SelectSingleNode("LayoutButtons[@Face='EquipmentDisplayItem$id']")
    Assert ($entry.Type -eq 'AbilCmd' -and $entry.AbilCmd -eq "EquipmentUse$id,Execute") "Item $i is not directly usable on Armory2"
    Assert ([int]$entry.Row -eq (($i-1)%3) -and [int]$entry.Column -eq [math]::Floor(($i-1)/3)) "Wrong equipment slot for item $i"
    $ability = $abilities.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='EquipmentUse$id']")
    $command = $ability.SelectSingleNode("CmdButtonArray[@index='Execute']")
    Assert ($command.DefaultButtonFace -eq "EquipmentDisplayItem$id" -and $armory.SelectSingleNode("AbilArray[@Link='EquipmentUse$id']")) "Wrong instant command for item $i"
    $requirement = $requirements.SelectSingleNode("/Catalog/CRequirement[@id='$($command.Requirements)']")
    Assert ($requirement.SelectSingleNode("NodeArray[@index='Show']").Link -eq "EquipmentUse${id}Show") "Missing first-equip visibility for $i"
    Assert ($requirement.SelectSingleNode("NodeArray[@index='Use']").Link -eq "EquipmentUse${id}Show") "Stale first-equip orders can bypass slot state for $i"
    $commitLink = 'EquipmentSlot' + [int][Math]::Floor(($i - 1) / 3) + 'Commit'
    Assert ($ability.SelectSingleNode("Cost/Cooldown[@Location='Player' and @Link='$commitLink' and @TimeUse='0.125']")) "Missing first-equip serialization for $i"
    Assert ($nodes.SelectSingleNode("/Catalog/CRequirementCountUpgrade[@id='EquipmentOwnedCount$id']/Count[@Link='EquipmentOwned$id' and @State='CompleteOnly']")) "Wrong ownership visibility gate for item $i"
    $upgrade = $upgrades.SelectSingleNode("/Catalog/CUpgrade[@id='EquipmentOwned$id']")
    Assert ($upgrade -and !$upgrade.EffectArray) "Item $i has gameplay attributes"
    $tooltip = $strings["Button/Tooltip/EquipmentDisplayItem$id"]
    $slot = [int][Math]::Ceiling($i / 3)
    $placeholder = [string]([char](64+$i)) * 4
    Assert ($tooltip -ceq "部位：$slot<n/>等级：<d ref=`"Effect,EquipmentLevel$id,MinCount`"/><n/>$placeholder") "Wrong concise tooltip for item $i"
    $swap = $abilities.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='EquipmentSwap$id']")
    $swapEntry = $main.SelectSingleNode("LayoutButtons[@AbilCmd='EquipmentSwap$id,Execute']")
    Assert ($swapEntry.Row -eq $entry.Row -and $swapEntry.Column -eq $entry.Column) "Wrong swap position for $i"
    Assert ($swap.SelectSingleNode("Cost/Resource[@index='Minerals' and @value='2000']")) "Wrong native swap cost for $i"
    $swapReq = $requirements.SelectSingleNode("/Catalog/CRequirement[@id='EquipmentSwap${id}Requirements']")
    Assert ($swapReq.SelectSingleNode("NodeArray[@index='Use']").Link -eq "EquipmentSwap${id}Show") "Stale swap can charge an already worn item $i"
    Assert ($swap.SelectSingleNode("Cost/Cooldown[@Location='Player' and @Link='$commitLink' and @TimeUse='0.125']")) "Swap uses a different transaction lock for $i"
    Assert ($strings["Button/Name/EquipmentWorn$id"].EndsWith('（已穿戴）')) "Missing worn label for $i"
    Assert ($main.SelectSingleNode("LayoutButtons[@AbilCmd='EquipmentWornDisplay,Research$i' and @Face='EquipmentWorn$id' and @Row='$($entry.Row)' and @Column='$($entry.Column)']") -and
            $abilities.SelectSingleNode("/Catalog/CAbilResearch[@id='EquipmentWornDisplay']/InfoArray[@index='Research$i' and not(Resource)]/Button[@Requirements='EquipmentWorn${id}Requirements']") -and
            $requirements.SelectSingleNode("/Catalog/CRequirement[@id='EquipmentWorn${id}Requirements' and NodeArray[@index='Show' and @Link='EquipmentWorn${id}Show'] and NodeArray[@index='Use' and @Link='EquipmentNotEquipped$id']]")) "Worn item $i must remain visible but disabled"
}
$triggerXml = New-Object System.Xml.XmlDocument
$triggerXml.Load((Join-Path $root 'Triggers'))
$custom = $triggerXml.SelectSingleNode('/TriggerData/Element[@Type="CustomScript" and @Id="ED200001"]')
Assert ($custom.ScriptCode.Trim() -eq 'include "Equipment"' -and $custom.InitFunc -eq 'Equipment_Init') 'GUI trigger source loses equipment initialization'
$bankInit = $triggerXml.SelectSingleNode('/TriggerData/Element[@Type="Trigger" and @Id="ED200010"]')
Assert ($bankInit.Action.Count -eq 7) 'GUI bank preload actions missing'
foreach ($ref in $bankInit.Action | Select-Object -First 6) {
    $call = $triggerXml.SelectSingleNode("/TriggerData/Element[@Type='FunctionCall' and @Id='$($ref.Id)']")
    Assert ($call.FunctionDef.Id -eq '00000292') 'Bank initialization is not a GUI BankLoad action'
    $name = $triggerXml.SelectSingleNode("/TriggerData/Element[@Type='Param' and @Id='$($call.Parameter[0].Id)']")
    Assert ($name.Value -eq 'EscapeFromTyron') 'Bank preload name cannot be recovered on editor save'
}
$localElements = @{}
foreach ($element in $triggerXml.TriggerData.Element) {
    $key = $element.GetAttribute('Type') + '/' + $element.GetAttribute('Id')
    Assert (!$localElements.ContainsKey($key)) "Duplicate GUI element $key"
    $localElements[$key] = $element
}
foreach ($ref in $triggerXml.SelectNodes('//*[@Type and @Id and not(self::Element) and not(@Library)]')) {
    Assert ($localElements.ContainsKey($ref.Type+'/'+$ref.Id)) "Unresolved GUI reference $($ref.OuterXml)"
}
$generated = Get-Content (Join-Path $root 'MapScript.galaxy') -Raw
Assert ($generated.Contains('include "Equipment"') -and $generated.Contains('    Equipment_Init();')) 'Generated script is not synchronized'
$spawn = $localElements['Trigger/1FE7742A']
$cameraCalls = @($spawn.Action | ForEach-Object { $localElements['FunctionCall/'+$_.Id] })
foreach ($player in 1..6) {
    $create = $cameraCalls[($player-1)*2]
    $camera = $cameraCalls[($player-1)*2+1]
    Assert ($create.FunctionDef.Id -eq '6C39A0DF' -and $camera.FunctionDef.Id -eq '00000123') "Camera runs before SCV creation for player $player"
    Assert ($camera.ScriptCode.Contains("PlayerType($player) == c_playerTypeUser && UnitGetOwner(UnitLastCreated()) == $player")) "Camera can target the wrong player's SCV"
    $pan = "CameraPan($player, UnitGetPosition(UnitLastCreated()), 0.0, -1.0, 10.0, false);"
    Assert ($camera.ScriptCode.Contains($pan) -and $generated -match "(?s)UnitCreate\(1, `"SCV2`", 0, $player,[^\r\n]+\r?\n[^\r\n]+\r?\n\s+$([regex]::Escape($pan))") "Starting camera is not synchronized for player $player"
}
[xml]$bankList = Get-Content (Join-Path $root 'BankList.xml') -Raw
Assert ($bankList.BankList.Bank.Count -eq 6) 'Bank is not preloaded for all six players'
foreach ($bank in $bankList.BankList.Bank) {
    Assert ($bank.Name -eq 'EscapeFromTyron') 'Bank preload can access a lobby bank'
}
$script = Get-Content (Join-Path $root 'Equipment.galaxy') -Raw
Assert ($script.Contains('const string c_equipmentBankName = "EscapeFromTyron";')) 'Equipment loader is not isolated from lobby banks'
Assert (!$generated.Contains('BankLoad("SCVhyqs2"')) 'Generated script still opens the lobby bank'
Assert ($script -notmatch 'BankVerify|BankOptionSet|PlayerHandle|UnitBehavior|UnitPropertySet') 'Unexpected validation, account restriction, or stat modification'
Assert ($script -notmatch 'PlayerModifyProperty|PlayerGetProperty') 'Equipment must not charge resources through Galaxy'

# Execute the actual Galaxy function bodies against mocked native APIs, not a second equip implementation.
$script = $script -replace 'int\[7\]\[13\] gv_equipmentLevels;', 'static int[,] gv_equipmentLevels = new int[7,13];'
$script = $script -replace 'int\[7\]\[4\] gv_equipmentSlots;', 'static int[,] gv_equipmentSlots = new int[7,4];'
$script = $script -replace '\[player\]\[item\]', '[player,item]' -replace '\[player\]\[slot\]', '[player,slot]'
$script = $script -replace '(?m)^trigger ', 'static trigger '
$script = $script -replace '(?m)^(string|int|void|bool) (Equipment_\w+\()', 'static $1 $2'
$harness = @'
using System;
using System.Collections.Generic;
using System.Xml;
public static class EquipmentHarness {
    class bank { public Dictionary<string,object> Items = new Dictionary<string,object>(); public bool Exists; public int Saves; }
    class unit { public int Owner; public string Type = "Armory2"; }
    class trigger {}
    const int c_messageAreaSubtitle=0, c_bankTypeInt=2, c_gameCatalogEffect=1, c_gameCatalogButton=2, c_abilEffectStageCast=3;
    const int c_playerPropMinerals=0, c_playerPropOperSubtract=1;
    static bank[] Banks = new bank[7];
    static Dictionary<string,int> Upgrades = new Dictionary<string,int>();
    static Dictionary<string,string> CatalogValues = new Dictionary<string,string>();
    static List<string> Messages = new List<string>();
    static int[] Money = new int[7];
    static unit Current = new unit();
    static string CurrentAbility;
    static XmlDocument AbilityData, RequirementData, NodeData;
    static HashSet<string> Registered = new HashSet<string>();
    static bool CatalogSuccess = true;
    static string IntToString(int x) { return x.ToString(); }
    static int PlayerGroupSingle(int p) { return p; }
    static string StringExternal(string key) { return key; }
    static void UIDisplayMessage(int p,int area,string key) { Messages.Add(p+":"+key); }
    static bool BankExists(string name,int p) { Check(name=="EscapeFromTyron","Unexpected bank name"); return Banks[p].Exists; }
    static bank BankLoad(string name,int p) { Check(name=="EscapeFromTyron","Unexpected bank name"); return Banks[p]; }
    static bool BankSectionExists(bank b,string section) { return b.Items.Count>0; }
    static bool BankKeyExists(bank b,string section,string key) { return b.Items.ContainsKey(key); }
    static bool BankValueIsType(bank b,string section,string key,int type) { return b.Items.ContainsKey(key) && b.Items[key] is int; }
    static int BankValueGetAsInt(bank b,string section,string key) { return BankValueIsType(b,section,key,2) ? (int)b.Items[key] : 0; }
    static void BankValueSetFromInt(bank b,string section,string key,int value) { b.Items[key]=value; }
    static void BankSave(bank b) { b.Saves++; b.Exists=true; }
    static bool CatalogFieldValueSet(int c,string entry,string field,int p,string value) {
        CatalogValues[p+"/"+entry+"/"+field]=value; return CatalogSuccess;
    }
    static int Count(int p,string id) { int n; return Upgrades.TryGetValue(p+"/"+id,out n) ? n : 0; }
    static void libNtve_gf_SetUpgradeLevelForPlayer(int p,string id,int level) {
        Upgrades[p+"/"+id]=level;
    }
    static unit EventUnit() { return Current; }
    static int UnitGetOwner(unit u) { return u.Owner; }
    static string UnitGetType(unit u) { return u.Type; }
    static string EventUnitAbility() { return CurrentAbility; }
    static string AbilityCommandGetAbility(string abil) { return abil; }
    static trigger TriggerCreate(string f) { return new trigger(); }
    static string AbilityCommand(string ability, int command) { Check(command==0,"Not an Execute command"); return ability; }
    static void TriggerAddEventUnitAbility(trigger t,unit u,string ability,int stage,bool shared) {
        Check(stage==c_abilEffectStageCast && Registered.Add(ability),"Invalid ability event registration");
    }
    static bool Node(int player,string id) {
        XmlElement node=(XmlElement)NodeData.SelectSingleNode("/Catalog/*[@id='"+id+"']");
        if(node.Name=="CRequirementCountUpgrade")
            return Count(player,((XmlElement)node.SelectSingleNode("Count")).GetAttribute("Link"))>0;
        XmlNodeList operands=node.SelectNodes("OperandArray");
        if(node.Name=="CRequirementNot") return !Node(player,((XmlElement)operands[0]).GetAttribute("value"));
        Check(node.Name=="CRequirementAnd" || node.Name=="CRequirementOr","Unknown requirement node");
        bool and=node.Name=="CRequirementAnd";
        foreach(XmlElement o in operands) if(Node(player,o.GetAttribute("value"))!=and) return !and;
        return and;
    }
    static XmlElement Requirements(string ability) {
        string path=ability.StartsWith("EquipmentWorn")
            ? "/Catalog/CAbilResearch[@id='EquipmentWornDisplay']/InfoArray/Button[@DefaultButtonFace='"+ability+"']"
            : "/Catalog/CAbilEffectInstant[@id='"+ability+"']/CmdButtonArray[@index='Execute']";
        XmlElement b=(XmlElement)AbilityData.SelectSingleNode(path);
        return (XmlElement)RequirementData.SelectSingleNode("/Catalog/CRequirement[@id='"+b.GetAttribute("Requirements")+"']");
    }
    static bool Click(int player,int item) {
        string visible=null;
        foreach(string variant in new[] {"Use","Swap","Worn"}) {
            string ability="Equipment"+variant+item.ToString("00");
            XmlElement req=Requirements(ability);
            if(!Node(player,((XmlElement)req.SelectSingleNode("NodeArray[@index='Show']")).GetAttribute("Link"))) continue;
            Check(visible==null,"Multiple variants shown in one slot");
            visible=ability;
        }
        if(visible==null) return false;
        return Issue(player,visible,item,new unit());
    }
    static HashSet<string> FrameCooldowns = new HashSet<string>();
    static bool Issue(int player,string visible,int item,unit armory, bool sameFrame=false) {
        if(!sameFrame) FrameCooldowns.Clear();
        XmlElement use=(XmlElement)Requirements(visible).SelectSingleNode("NodeArray[@index='Use']");
        if(use!=null && !Node(player,use.GetAttribute("Link"))) return false;
        XmlElement resource=(XmlElement)AbilityData.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='"+visible+"']/Cost/Resource[@index='Minerals']");
        int cost=resource==null ? 0 : Int32.Parse(resource.GetAttribute("value"));
        XmlElement cooldown=(XmlElement)AbilityData.SelectSingleNode("/Catalog/CAbilEffectInstant[@id='"+visible+"']/Cost/Cooldown");
        string key=cooldown==null ? null : player+":"+cooldown.GetAttribute("Link");
        if(Money[player]<cost || (key!=null && FrameCooldowns.Contains(key))) return false;
        if(key!=null) FrameCooldowns.Add(key);
        Money[player]-=cost;
        Check(Registered.Contains(visible),"Executable equipment command has no handler");
        Current=armory; Current.Owner=player; CurrentAbility=visible;
        int slot=Equipment_Slot(item), previous=gv_equipmentSlots[player,slot];
        Equipment_OnUse(false,true);
        return gv_equipmentSlots[player,slot]!=previous;
    }
    static void Check(bool v,string message) { if(!v) throw new Exception(message); }
    public static void Run(string root) {
        AbilityData=new XmlDocument(); AbilityData.Load(root+@"\Base.SC2Data\GameData\AbilData.xml");
        RequirementData=new XmlDocument(); RequirementData.Load(root+@"\Base.SC2Data\GameData\RequirementData.xml");
        NodeData=new XmlDocument(); NodeData.Load(root+@"\Base.SC2Data\GameData\RequirementNodeData.xml");
        for(int p=1;p<=6;p++) { Banks[p]=new bank(); Money[p]=10000; }
        Banks[1].Exists=true;
        for(int i=1;i<=12;i++) Banks[1].Items["item"+i]=i*10;
        Banks[1].Items["item3"]=0;
        Banks[1].Items["item6"]=-10;
        Banks[1].Items["item9"]="invalid";
        Banks[2].Exists=true; Banks[2].Items["item1"]=99;
        Banks[3].Exists=true;
        Equipment_Init();
        Check(Registered.Count==24,"Not all equipment commands registered");
        Equipment_LoadBanks();
        Check(gv_equipmentLevels[1,2]==20 && gv_equipmentLevels[2,1]==99,"Levels not loaded per player");
        Check(!Click(1,3) && !Click(1,6) && !Click(1,9),"Locked/invalid item equip succeeded");
        Check(Messages.Contains("1:Equipment/Error/NegativeLevel") && Messages.Contains("1:Equipment/Error/LevelType"),"Malformed levels are not reported");
        Check(Messages.Contains("3:Equipment/Error/BankSection"),"Missing player section not reported");
        Check(Banks[1].Saves==0 && Banks[2].Saves==0 && Banks[3].Saves==0,"Existing banks were overwritten");
        Check(Banks[4].Saves==1 && Banks[4].Items.Count==12,"Missing bank template not created");
        Check(Click(1,1) && Money[1]==10000,"First equip must be free");
        Check(!Click(1,1) && Money[1]==10000,"Repeated equip was charged");
        Check(Click(1,2) && Money[1]==8000 && gv_equipmentSlots[1,0]==2,"Swap did not cost exactly 2000");
        Check(!Issue(1,"EquipmentSwap01",1,new unit(),true) && Money[1]==8000,
              "Another armory could charge a different swap in the same slot and frame");
        Check(!Issue(1,"EquipmentSwap02",2,new unit()) && !Issue(1,"EquipmentUse01",1,new unit()) && Money[1]==8000,
              "Another armory could charge a stale swap or apply a stale first equip");
        Check(Count(1,"EquipmentEquipped01")==0 && Count(1,"EquipmentEquipped02")==1,"Swap did not move the worn marker");
        Check(Click(1,4) && Click(1,7) && Click(1,10) && Money[1]==8000,"Different slot first equips were charged");
        Check(Click(1,5) && Click(1,8) && Click(1,11) && Money[1]==2000,"Other-slot replacements did not cost 2000 each");
        Check(Click(1,12) && Money[1]==0 && gv_equipmentSlots[1,3]==12,"Fourth slot swap failed");
        Check(!Click(1,10) && Money[1]==0 && gv_equipmentSlots[1,3]==12,"Insufficient minerals changed equipment");
        Check(Click(2,1) && Money[2]==10000 && gv_equipmentSlots[1,0]==2,"Player equipment or prices leaked");
        Check(CatalogValues["1/EquipmentLevel02/MinCount"]=="20","Tooltip level is incorrect");
        Current.Owner=1; Current.Type="Factory2"; CurrentAbility="EquipmentUse01";
        Equipment_OnUse(false,true);
        Check(gv_equipmentSlots[1,0]==2,"Non-armory event changed equipment");
        Check(Equipment_ImproveWorn(1) && gv_equipmentLevels[1,2]==21
              && CatalogValues["1/EquipmentLevel02/MinCount"]=="21","In-match refinement did not update the worn item");
        Check(!Equipment_ImproveWorn(3),"Unequipped player could spend a refinement");
        Check(Equipment_TryGrantLevel(3,12,30) && gv_equipmentLevels[3,12]==30 && gv_equipmentLevels[1,12]!=30,
              "Supply level grant did not stay with its recipient");
        Check(!Equipment_TryGrantLevel(3,12,29) && gv_equipmentLevels[3,12]==30,"Supply reward downgraded equipment");
        CatalogSuccess=false;
        Check(!Equipment_TryGrantLevel(3,12,31) && gv_equipmentLevels[3,12]==30,"Failed supply catalog write changed gear");
        Check(!Equipment_ImproveWorn(1) && gv_equipmentLevels[1,2]==21,"Refinement changed state when the catalog write failed");
        Equipment_LoadBanks();
        Check(Messages.Contains("1:Equipment/Error/Catalog"),"Catalog error is silent");
        Check((int)Banks[1].Items["item2"]==20 && Banks[1].Saves==0,"Equip altered the saved item levels");
    }
'@
Add-Type -TypeDefinition ($harness + "`n" + $script + "`n}") -ErrorAction Stop
[EquipmentHarness]::Run($root)

$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('equipment-bank-test-' + [Guid]::NewGuid().ToString('N'))
[void](New-Item $temp -ItemType Directory)
try {
    $exe = Join-Path $temp 'EscapeFromTyronBankGenerator.exe'
    & (Join-Path $root 'tools\Build-EquipmentBankGenerator.ps1') -OutputPath $exe | Out-Null
    $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($exe))
    $type = $assembly.GetType('EquipmentBankGenerator')
    $writeBank = $type.GetMethod('WriteNew', [Reflection.BindingFlags]'Static,NonPublic')
    $resolve = $type.GetMethod('PublisherDirectory', [Reflection.BindingFlags]'Static,NonPublic')
    $profile = Join-Path $temp 'Accounts\12345\5-S2-1-42'
    [void][IO.Directory]::CreateDirectory($profile)
    $destination = $resolve.Invoke($null, @($temp.PSObject.BaseObject, $profile.PSObject.BaseObject))
    Assert ($destination -ceq (Join-Path $profile 'Banks\5-S2-1-12647083')) 'Incorrect publisher directory'
    $lobbyPath = Join-Path $profile 'Banks\5-S2-1-11192140\SCVhyqs2.SC2Bank'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $lobbyPath))
    [System.IO.File]::WriteAllText($lobbyPath, 'protected lobby save')
    $bankArgs = @($destination.PSObject.BaseObject, [int[]]@(10,20,0,40,50,0,70,80,0,100,110,[int]::MaxValue))
    $bankPath = $writeBank.Invoke($null, $bankArgs)
    $first = [System.IO.File]::ReadAllText($bankPath)
    [xml]$bankXml = $first
    Assert ($bankXml.Bank.Section.Key.Count -eq 12) 'Generated bank does not have twelve items'
    Assert ($bankXml.SelectSingleNode('/Bank/Section/Key[@name="item3"]/Value').int -eq '0') 'Test bank does not cover hidden equipment'
    $refused = $false
    try { $writeBank.Invoke($null, $bankArgs) } catch { $refused = $_.Exception.GetBaseException() -is [IO.IOException] }
    Assert ($refused -and [System.IO.File]::ReadAllText($bankPath) -ceq $first) 'Generator overwrites banks without confirmation'
    Assert ([System.IO.File]::ReadAllText($lobbyPath) -ceq 'protected lobby save') 'Generator modified the lobby bank'
}
finally {
    [IO.Directory]::Delete($temp, $true)
}
Write-Output "PASS: $checks catalog/source checks; Galaxy equipment logic exercised against mocked natives; built EXE bank output verified without launching its UI."
