#!/usr/bin/env python3
"""
verify_v1.py
Comprehensive Automated QA & Cross-Agent Integration Verifier for
Rancakara City RP (Roblox Version 1.0).

Checks:
1. Presence of all active Version 1.0 Luau scripts across ReplicatedStorage,
   ServerScriptService, StarterPlayerScripts, and StarterGui, plus v1.0 documentation.
2. Lexical & Structural Syntax Verification across all .luau files:
   - Balanced block keywords (`function`, `if`, `do`, `repeat` vs `end`/`until`)
     accounting for Luau inline `if ... then ... else ...` expressions and
     type-annotation `(...) -> ...` function types.
   - Balanced parentheses `()`, braces `{}`, and brackets `[]`.
   - Unterminated string literals or multiline comments.
3. Cross-Script RemoteEvent / RemoteFunction Consistency:
   - Ensures every remote referenced across client & server scripts is registered
     in `ReplicatedStorage/Shared/Remotes.luau` or dynamically created on boot.
4. Cross-Script BindableEvent & Player Attribute Consistency.
"""

from __future__ import annotations
import re
import sys
from pathlib import Path
from typing import Dict, List, Set, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT_DIR / "src"
DOCS_DIR = ROOT_DIR / "docs"

EXPECTED_LUAU_FILES = [
    "src/ReplicatedStorage/Shared/AvatarCatalog.luau",
    "src/ReplicatedStorage/Shared/GameConfig.luau",
    "src/ReplicatedStorage/Shared/Types.luau",
    "src/ReplicatedStorage/Shared/Remotes.luau",
    "src/ReplicatedStorage/Shared/VehicleCatalog.luau",
    "src/ServerScriptService/WorldBuilderService.script.luau",
    "src/ServerScriptService/DestructionService.script.luau",
    "src/ServerScriptService/TrafficAndNPCAIService.script.luau",
    "src/ServerScriptService/WeatherTimeService.script.luau",
    "src/ServerScriptService/VehicleService.script.luau",
    "src/ServerScriptService/FuelService.script.luau",
    "src/ServerScriptService/BankService.script.luau",
    "src/ServerScriptService/MedicalService.script.luau",
    "src/ServerScriptService/ChaosAndEconomyService.script.luau",
    "src/ServerScriptService/PoliceHeatService.script.luau",
    "src/ServerScriptService/GarageAndShopService.script.luau",
    "src/ServerScriptService/PlayerDataService.script.luau",
    "src/ServerScriptService/ProgressionAndLevelsService.script.luau",
    "src/ServerScriptService/MonetizationService.script.luau",
    "src/ServerScriptService/AvatarCustomizationService.script.luau",
    "src/ServerScriptService/GraphicsAndAtmosphereService.script.luau",
    "src/ServerScriptService/AutomatedSelfTest.script.luau",
    "src/ServerScriptService/RoleplayJobsService.script.luau",
    "src/StarterPlayer/StarterPlayerScripts/CrossPlatformController.client.luau",
    "src/StarterPlayer/StarterPlayerScripts/VehicleClientController.client.luau",
    "src/StarterPlayer/StarterPlayerScripts/OnFootController.client.luau",
    "src/StarterPlayer/StarterPlayerScripts/CameraAndFXController.client.luau",
    "src/StarterGui/GameHUD.client.luau",
    "src/StarterGui/RoleplayJobsUI.client.luau",
    "src/StarterGui/SpeedShopUI.client.luau",
    "src/StarterGui/CharacterCreatorAndWardrobeUI.client.luau",
]

EXPECTED_DOC_FILES = [
    "docs/V1.0-GAME-GUIDE-AND-INSTRUCTIONS.md",
    "docs/MONETIZATION-PLAN.md",
]


def strip_comments_and_strings(source: str) -> Tuple[str, List[str]]:
    """
    Strips Luau comments, strings, and interpolated strings while preserving
    newlines so line numbers stay accurate. Returns (cleaned_code, errors).
    """
    errors: List[str] = []
    out: List[str] = []
    i = 0
    n = len(source)
    line = 1

    while i < n:
        ch = source[i]
        if ch == "\n":
            line += 1
            out.append("\n")
            i += 1
            continue

        # Check for comment `--`
        if ch == "-" and i + 1 < n and source[i + 1] == "-":
            i += 2
            # Check for long comment `--[=[`
            if i < n and source[i] == "[":
                eq_count = 0
                j = i + 1
                while j < n and source[j] == "=":
                    eq_count += 1
                    j += 1
                if j < n and source[j] == "[":
                    close_pat = "]" + ("=" * eq_count) + "]"
                    end_idx = source.find(close_pat, j + 1)
                    if end_idx == -1:
                        errors.append(f"Line {line}: Unterminated multiline comment")
                        break
                    segment = source[i : end_idx + len(close_pat)]
                    newlines = segment.count("\n")
                    line += newlines
                    out.append("\n" * newlines)
                    i = end_idx + len(close_pat)
                    continue
            # Single-line comment
            while i < n and source[i] != "\n":
                i += 1
            continue

        # Check for long string `[=[`
        if ch == "[":
            eq_count = 0
            j = i + 1
            while j < n and source[j] == "=":
                eq_count += 1
                j += 1
            if j < n and source[j] == "[" and (eq_count > 0 or (i == 0 or source[i - 1] not in ")]}_0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")):
                if j == i + 1 or eq_count > 0:
                    close_pat = "]" + ("=" * eq_count) + "]"
                    end_idx = source.find(close_pat, j + 1)
                    if end_idx == -1:
                        errors.append(f"Line {line}: Unterminated multiline string")
                        break
                    segment = source[i : end_idx + len(close_pat)]
                    newlines = segment.count("\n")
                    line += newlines
                    out.append('""' + ("\n" * newlines))
                    i = end_idx + len(close_pat)
                    continue

        # Check for single/double/backtick string
        if ch in ('"', "'", "`"):
            quote = ch
            start_line = line
            i += 1
            while i < n:
                c = source[i]
                if c == "\\":
                    if i + 1 < n and source[i + 1] == "\n":
                        line += 1
                        out.append("\n")
                    i += 2
                    continue
                if c == quote:
                    i += 1
                    break
                if c == "\n":
                    errors.append(f"Line {start_line}: Unterminated string literal ({quote})")
                    break
                i += 1
            out.append('""')
            continue

        out.append(ch)
        i += 1

    return "".join(out), errors


def check_luau_syntax(path: Path) -> List[str]:
    raw = path.read_text(encoding="utf-8")
    cleaned, lex_errors = strip_comments_and_strings(raw)
    if lex_errors:
        return lex_errors

    errors: List[str] = []

    # 1. Check balanced (), {}, []
    stack: List[Tuple[str, int]] = []
    pairs = {")": "(", "}": "{", "]": "["}
    line = 1
    for ch in cleaned:
        if ch == "\n":
            line += 1
        elif ch in "({[":
            stack.append((ch, line))
        elif ch in ")}]":
            if not stack or stack[-1][0] != pairs[ch]:
                errors.append(f"Line {line}: Unmatched closing '{ch}'")
            else:
                stack.pop()
    for open_ch, open_line in stack:
        errors.append(f"Line {open_line}: Unclosed '{open_ch}'")

    # 2. Check balanced block keywords vs `end` / `until`
    # Note: In Luau:
    # - `for ... do` and `while ... do` open ONE block (closed by ONE `end`), so
    #   we count `function`, statement-`if`, and `do` (which covers `for..do`, `while..do`, and standalone `do`).
    # - Inline conditional expressions (`= if cond then a else b`, `return if ...`, `(if ...`, `, if ...`)
    #   do NOT have an `end`.
    tokens = re.finditer(
        r"\b(function|if|then|else|elseif|do|repeat|until|end|for|while)\b",
        cleaned,
    )
    token_list = [(m.group(1), m.start(), cleaned[: m.start()].count("\n") + 1) for m in tokens]

    block_depth = 0
    repeat_depth = 0
    idx = 0
    total_tokens = len(token_list)

    while idx < total_tokens:
        tok, pos, tok_line = token_list[idx]

        if tok == "function":
            block_depth += 1
        elif tok == "do":
            block_depth += 1
        elif tok == "if":
            # Determine if this `if` is a Luau inline expression (`if x then y else z`).
            # In Luau, an inline `if` is immediately preceded by an expression operator
            # (`=`, `(`, `,`, `{`, `:`, `+`, `-`, `*`, `..`, `return`, `and`, `or`, `not`).
            # Note: `then` and `else` are only expression prefixes when they belong to an
            # outer inline `if`, which always has `else` on the same line or preceding operator.
            prefix = cleaned[:pos].rstrip()
            is_inline_if = False
            if prefix.endswith(("=", "(", ",", "{", ":", "+", "-", "*", "..")):
                is_inline_if = True
            else:
                prev_word_match = re.search(r"(\b\w+)\s*$", prefix)
                if prev_word_match and prev_word_match.group(1) in (
                    "return",
                    "elseif",
                    "and",
                    "or",
                    "not",
                ):
                    is_inline_if = True
                elif prev_word_match and prev_word_match.group(1) in ("then", "else"):
                    # Only an inline `if` if `then`/`else` is on the same line as `if`
                    line_start = cleaned.rfind("\n", 0, pos) + 1
                    if re.search(r"\b(then|else)\s*$", cleaned[line_start:pos]):
                        is_inline_if = True
            if not is_inline_if:
                block_depth += 1
        elif tok == "repeat":
            repeat_depth += 1
        elif tok == "until":
            repeat_depth -= 1
            if repeat_depth < 0:
                errors.append(f"Line {tok_line}: 'until' without matching 'repeat'")
                repeat_depth = 0
        elif tok == "end":
            block_depth -= 1
            if block_depth < 0:
                errors.append(f"Line {tok_line}: Extra 'end' keyword")
                block_depth = 0

        idx += 1

    if block_depth != 0:
        errors.append(f"Unbalanced block depth at EOF (remaining open blocks = {block_depth})")
    if repeat_depth != 0:
        errors.append(f"Unbalanced repeat/until depth at EOF (remaining = {repeat_depth})")

    return errors


def extract_remotes_from_shared(remotes_path: Path) -> Set[str]:
    text = remotes_path.read_text(encoding="utf-8")
    names = set(re.findall(r'Name\s*=\s*"([A-Za-z0-9_]+)"', text))
    return names


def audit_remote_references(luau_files: List[Path], shared_remotes: Set[str]) -> Tuple[Set[str], List[str]]:
    referenced: Set[str] = set()
    patterns = [
        r'ensureRemoteEvent\([^,]+,\s*"([A-Za-z0-9_]+)"\)',
        r'ensureRemoteFunction\([^,]+,\s*"([A-Za-z0-9_]+)"\)',
        r'findRemoteEvent\("([A-Za-z0-9_]+)"\)',
        r'findRemoteFunction\("([A-Za-z0-9_]+)"\)',
        r'getRemoteEvent\("([A-Za-z0-9_]+)"\)',
        r'connectRemote\("([A-Za-z0-9_]+)"',
        r'bindEvent\("([A-Za-z0-9_]+)"',
    ]
    for path in luau_files:
        text = path.read_text(encoding="utf-8")
        for pat in patterns:
            for m in re.finditer(pat, text):
                referenced.add(m.group(1))

    warnings: List[str] = []
    # Check if any referenced remote in Remotes folder is missing from Remotes.luau
    ignored_root_aliases = {
        "DestructionEvent",
        "StuntEvent",
        "StyleCalloutEvent",
        "MissionUpdateEvent",
        "LevelUpEvent",
        "PoliceAlertEvent",
        "PlayerBustedEvent",
        "PoliceTakedown",
        "GarageEvent",
        "SpeedShopEvent",
        "MechanicRepairEvent",
        "CameraShake",
    }
    for rem in sorted(referenced):
        if rem not in shared_remotes and rem not in ignored_root_aliases:
            warnings.append(f"Remote '{rem}' is referenced in scripts but not listed in Remotes.luau REMOTE_SPECS")
    return referenced, warnings


VALID_ROBLOX_ENUMS: Dict[str, Set[str]] = {
    "AutomaticSize": {"None", "X", "Y", "XY"},
    "ApplyStrokeMode": {"Contextual", "Border"},
    "CameraType": {"Fixed", "Attach", "Watch", "Track", "Follow", "Custom", "Scriptable", "Orbital"},
    "ContextActionResult": {"Sink", "Pass"},
    "CoreGuiType": {"PlayerList", "Health", "Backpack", "Chat", "All", "EmotesMenu", "SelfView", "Captures"},
    "EasingDirection": {"In", "Out", "InOut"},
    "EasingStyle": {"Linear", "Sine", "Back", "Quad", "Quart", "Quint", "Bounce", "Elastic", "Exponential", "Circular", "Cubic"},
    "FillDirection": {"Horizontal", "Vertical"},
    "Font": {"Legacy", "Arial", "ArialBold", "SourceSans", "SourceSansBold", "SourceSansLight", "SourceSansItalic", "SourceSansSemibold", "Bodoni", "Garamond", "Cartoon", "Code", "Highway", "SciFi", "Arcade", "Fantasy", "Antique", "Gotham", "GothamMedium", "GothamBold", "GothamBlack", "AmaticSC", "Bangers", "Creepster", "DenkOne", "Fondamento", "FredokaOne", "GrenzeGotisch", "IndieFlower", "JosefinSans", "Jura", "Kalam", "LuckiestGuy", "Merriweather", "Michroma", "Nunito", "Oswald", "PatrickHand", "PermanentMarker", "PlayfairDisplay", "Roboto", "RobotoCondensed", "RobotoMono", "Sarpanch", "SpecialElite", "TitilliumWeb", "Ubuntu", "BuilderSans", "BuilderSansMedium", "BuilderSansBold", "BuilderSansExtraBold"},
    "HorizontalAlignment": {"Center", "Left", "Right"},
    "HumanoidDisplayDistanceType": {"Viewer", "Subject", "None"},
    "HumanoidRigType": {"R6", "R15"},
    "HumanoidStateType": {"FallingDown", "Running", "RunningNoPhysics", "Climbing", "StrafingNoPhysics", "Ragdoll", "GettingUp", "Jumping", "Landed", "Flying", "Freefall", "Seated", "PlatformStanding", "Dead", "Swimming", "Physics", "None"},
    "KeyCode": {"Unknown", "Backspace", "Tab", "Clear", "Return", "Pause", "Escape", "Space", "LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt", "Up", "Down", "Right", "Left", "Insert", "Home", "End", "PageUp", "PageDown", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12", "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "ButtonX", "ButtonY", "ButtonA", "ButtonB", "ButtonR1", "ButtonL1", "ButtonR2", "ButtonL2", "ButtonR3", "ButtonL3", "ButtonStart", "ButtonSelect", "DPadLeft", "DPadRight", "DPadUp", "DPadDown", "Thumbstick1", "Thumbstick2"},
    "Material": {"Plastic", "SmoothPlastic", "Neon", "Wood", "WoodPlanks", "Marble", "Slate", "Concrete", "Granite", "Brick", "Pebble", "Cobblestone", "Rock", "Sandstone", "Basalt", "CrackedLava", "Limestone", "Pavement", "CorrodedMetal", "DiamondPlate", "Foil", "Metal", "Grass", "LeafyGrass", "Sand", "Fabric", "Snow", "Mud", "Ground", "Asphalt", "Salt", "Ice", "Glacier", "Glass", "ForceField", "Air", "Water", "Cardboard", "Carpet", "CeramicTiles", "ClayRoofTiles", "RoofShingles", "Leather", "Plaster", "Rubber"},
    "MeshType": {"Head", "Torso", "Wedge", "Sphere", "Cylinder", "FileMesh", "Brick", "Prism", "Pyramid", "ParallelRamp", "RightAngleRamp", "CornerWedge"},
    "NormalId": {"Top", "Bottom", "Back", "Front", "Right", "Left"},
    "PartType": {"Ball", "Block", "Cylinder", "Wedge", "CornerWedge"},
    "ParticleOrientation": {"FacingCamera", "FacingCameraWorldUp", "VelocityParallel", "VelocityPerpendicular"},
    "ProductPurchaseDecision": {"NotProcessedYet", "PurchaseGranted"},
    "ProximityPromptExclusivity": {"OnePerButton", "OneGlobally", "AlwaysShow"},
    "RaycastFilterType": {"Exclude", "Include", "Blacklist", "Whitelist"},
    "RenderPriority": {"First", "Input", "Camera", "Character", "Last"},
    "RollOffMode": {"Inverse", "Linear", "LinearSquare", "InverseTapered"},
    "ScaleType": {"Stretch", "Slice", "Tile", "Fit", "Crop"},
    "ScrollingDirection": {"X", "Y", "XY"},
    "SortOrder": {"LayoutOrder", "Name", "Custom"},
    "SurfaceGuiSizingMode": {"FixedSize", "PixelsPerStud"},
    "SurfaceType": {"Smooth", "Glue", "Weld", "Studs", "Inlet", "Universal", "Hinge", "Motor", "SteppingMotor", "SmoothNoOutlines"},
    "Technology": {"Legacy", "Voxel", "Compatibility", "ShadowMap", "Future"},
    "TextTruncate": {"None", "AtEnd", "SplitWord"},
    "TextXAlignment": {"Left", "Right", "Center"},
    "TextYAlignment": {"Top", "Center", "Bottom"},
    "UserInputState": {"Begin", "Change", "End", "Cancel", "None"},
    "UserInputType": {"MouseButton1", "MouseButton2", "MouseButton3", "MouseWheel", "MouseMovement", "Touch", "Keyboard", "Focus", "Accelerometer", "Gyro", "Gamepad1", "Gamepad2", "Gamepad3", "Gamepad4", "TextInput", "InputMethod", "None"},
    "VerticalAlignment": {"Center", "Top", "Bottom"},
    "VibrationMotor": {"Large", "Small", "LeftTrigger", "RightTrigger", "LeftHand", "RightHand"},
    "ZIndexBehavior": {"Global", "Sibling"},
}


def audit_enum_values(luau_files: List[Path]) -> Tuple[int, List[str]]:
    total_refs = 0
    invalid: List[str] = []
    for path in luau_files:
        raw = path.read_text(encoding="utf-8")
        cleaned, _ = strip_comments_and_strings(raw)
        rel = path.relative_to(ROOT_DIR)
        for m in re.finditer(r"\bEnum\.([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)\b", cleaned):
            total_refs += 1
            e_type, e_val = m.group(1), m.group(2)
            line_no = cleaned[: m.start()].count("\n") + 1
            if e_type not in VALID_ROBLOX_ENUMS:
                invalid.append(f"{rel}:{line_no} -> Unknown Enum type 'Enum.{e_type}.{e_val}'")
            elif e_val not in VALID_ROBLOX_ENUMS[e_type]:
                invalid.append(f"{rel}:{line_no} -> Invalid Enum value 'Enum.{e_type}.{e_val}'")
    return total_refs, invalid



def audit_roleplay_job_security() -> List[str]:
    errors: List[str] = []
    jobs = (SRC_DIR / "ServerScriptService" / "RoleplayJobsService.script.luau").read_text(encoding="utf-8")
    for required in (
        'player:GetAttribute("DataLoaded") ~= true',
        'roleRequestTimes[player.UserId] and now - roleRequestTimes[player.UserId] < 0.5',
        'shiftRequestTimes[player.UserId] and now - shiftRequestTimes[player.UserId] < 0.75',
        'triggeringPlayer ~= player or not state.active or state.marker ~= marker or state.completing',
        'player:GetAttribute("Role") ~= role',
        'state.completing = true',
    ):
        if required not in jobs:
            errors.append(f"RoleplayJobsService is missing server-side job protection: {required}")
    if 'CompleteRoleJob.OnServerEvent:Connect(function(_player: Player) end)' not in jobs:
        errors.append("Legacy client completion remote must remain non-authoritative")
    return errors


def audit_police_roleplay_security() -> List[str]:
    """Police actions must be role-gated, close-range, server-owned, and respected by movement."""
    errors: List[str] = []
    police = (SRC_DIR / "ServerScriptService" / "PoliceHeatService.script.luau").read_text(encoding="utf-8")
    movement = (SRC_DIR / "StarterPlayer" / "StarterPlayerScripts" / "OnFootController.client.luau").read_text(encoding="utf-8")
    for required in (
        'officer:GetAttribute("Role") ~= "Police Officer"',
        'officer:GetAttribute("DataLoaded") ~= true',
        "INTERACTION_DISTANCE",
        'target:SetAttribute("IsDetained", true)',
        "releaseTarget(target, true)",
        'spendCash :: BindableFunction):Invoke(target, CITATION_AMOUNT, "Police citation")',
    ):
        if required not in police:
            errors.append(f"Police roleplay is missing server-side protection or action: {required}")
    if 'localPlayer:GetAttribute("IsDetained") == true' not in movement or "hum.WalkSpeed = 0" not in movement:
        errors.append("On-foot controller must enforce server-replicated detention state")
    return errors




def audit_police_arrest_and_jail() -> List[str]:
    """Arrest must require prior detention and use tagged precinct spawns."""
    errors: List[str] = []
    police = (SRC_DIR / "ServerScriptService" / "PoliceHeatService.script.luau").read_text(encoding="utf-8")
    world = (SRC_DIR / "ServerScriptService" / "WorldBuilderService.script.luau").read_text(encoding="utf-8")
    for required in (
        'kind = "Arrest"',
        'bookPrisoner(officer, target, targetHumanoid)',
        'local detained = detainedStates[target.UserId]',
        'target:SetAttribute("IsJailed", true)',
        'task.delay(JAIL_DURATION',
        'releaseJailed(target, false)',
        'findTaggedPart("RoleplayJailCellSpawn")',
        'officer:GetAttribute("Role") ~= "Police Officer"',
    ):
        if required not in police:
            errors.append(f"Police arrest/jail is missing a server guard or lifecycle action: {required}")
    for required in ('buildPolicePrecinct(origin)', 'RoleplayJailCellSpawn', 'RoleplayJailReleaseSpawn'):
        if required not in world:
            errors.append(f"World builder is missing precinct infrastructure: {required}")
    return errors

def audit_medical_roleplay_security() -> List[str]:
    """Hospital check-in and paramedic treatment must be server-authoritative."""
    errors: List[str] = []
    medical = (SRC_DIR / "ServerScriptService" / "MedicalService.script.luau").read_text(encoding="utf-8")
    world = (SRC_DIR / "ServerScriptService" / "WorldBuilderService.script.luau").read_text(encoding="utf-8")
    for required in (
        'player:GetAttribute("DataLoaded") ~= true',
        'spendCash :: BindableFunction):Invoke(player, HOSPITAL_COST, "Hospital treatment")',
        'paramedic:GetAttribute("Role") ~= "Paramedic"',
        'patientHumanoid.Health = math.min(patientHumanoid.MaxHealth',
        'CollectionService:GetInstanceAddedSignal("RoleplayHospitalReception")',
        'MAX_DISTANCE',
    ):
        if required not in medical:
            errors.append(f"MedicalService is missing server-side protection or treatment: {required}")
    if 'CollectionService:AddTag(reception, "RoleplayHospitalReception")' not in world:
        errors.append("Hospital reception must be tagged for the medical service")
    return errors

def audit_roleplay_progression_sources() -> List[str]:
    """XP must come from verified roleplay work, not retired arcade actions."""
    errors: List[str] = []
    progression = (SRC_DIR / "ServerScriptService" / "ProgressionAndLevelsService.script.luau").read_text(encoding="utf-8")
    jobs = (SRC_DIR / "ServerScriptService" / "RoleplayJobsService.script.luau").read_text(encoding="utf-8")
    for retired in (
        "DestructionBindable.Event:Connect",
        "OnObjectDestroyedBindable.Event:Connect",
        "StuntBindable.Event:Connect",
        "PoliceTakedownBindable.Event:Connect",
        'GetAttributeChangedSignal("TotalDestructions")',
        'GetAttributeChangedSignal("ComboCount")',
        'GetAttributeChangedSignal("CopTakedowns")',
        'GetAttributeChangedSignal("MissionsCompleted")',
        'GetAttributeChangedSignal("CampaignAct")',
        'GetAttributeChangedSignal("CampaignCompleted")',
    ):
        if retired in progression:
            errors.append(f"Progression still awards XP from retired arcade source: {retired}")
    if "AwardXPBindable.Event:Connect" not in progression:
        errors.append("Progression must accept server-only AwardXPEvent")
    for required in (
        "local xpRewards = { Mechanic = 120, Paramedic = 180, [\"Delivery Driver\"] = 120, [\"Police Officer\"] = 100 }",
        'awardXPEvent:Fire(player, xpRewards[role] or 100, "RoleplayJob:" .. role)',
        "awardJobXP(player, role)",
    ):
        if required not in jobs:
            errors.append(f"Roleplay job completion is missing XP integration: {required}")
    if jobs.count("awardJobXP(player, role)") != 2:
        errors.append("XP must be awarded exactly once for each job completion path")
    return errors


def audit_progression_load_order() -> List[str]:
    """Progression must wait for the persisted profile before publishing state or accepting XP."""
    errors: List[str] = []
    progression = (SRC_DIR / "ServerScriptService" / "ProgressionAndLevelsService.script.luau").read_text(encoding="utf-8")
    jobs = (SRC_DIR / "ServerScriptService" / "RoleplayJobsService.script.luau").read_text(encoding="utf-8")
    if 'while player.Parent == Players and player:GetAttribute("DataLoaded") ~= true do' not in progression:
        errors.append("Progression setup must wait for the saved profile before reading Level and XP")
    if 'player:SetAttribute("ProgressionReady", true)' not in progression:
        errors.append("Progression must publish readiness only after restoring and syncing saved state")
    if 'player:GetAttribute("ProgressionReady") ~= true' not in progression:
        errors.append("XP awards must reject requests until progression state is initialized")
    if 'player:GetAttribute("ProgressionReady") ~= true' not in jobs:
        errors.append("Roleplay shifts must not start before progression initialization completes")
    if "numericXP == math.huge" not in progression or "numericXP <= 0" not in progression:
        errors.append("XP entry point must reject non-finite and non-positive awards")
    return errors


def audit_vehicle_fuel_rp() -> List[str]:
    """Fuel must be server-owned, paid at city pumps, and visible in the HUD."""
    errors: List[str] = []
    fuel = (SRC_DIR / "ServerScriptService" / "FuelService.script.luau").read_text(encoding="utf-8")
    vehicle = (SRC_DIR / "ServerScriptService" / "VehicleService.script.luau").read_text(encoding="utf-8")
    world = (SRC_DIR / "ServerScriptService" / "WorldBuilderService.script.luau").read_text(encoding="utf-8")
    hud = (SRC_DIR / "StarterGui" / "GameHUD.client.luau").read_text(encoding="utf-8")
    builder = (ROOT_DIR / "tools" / "build_rbxlx.py").read_text(encoding="utf-8")
    for required in ('CollectionService:GetTagged("CityFuelPump")', 'spendCash:Invoke(player, cost, "Fuel refill")', 'BURN_PER_SECOND', 'fuel <= 0', 'OwnerUserId'):
        if required not in fuel:
            errors.append(f"Fuel service missing required server behavior: {required}")
    if 'CollectionService:AddTag(m, "CityFuelPump")' not in world or 'prompt.Name = "RefuelVehiclePrompt"' not in world:
        errors.append("Gas station fuel pumps are not interactive")
    if 'vehicle:SetAttribute("Fuel", math.clamp(tonumber(player:GetAttribute("VehicleFuel")) or 100, 0, 100))' not in vehicle:
        errors.append("New vehicles do not initialize fuel from the saved player profile")
    if 'WaitForChild("Fuel")' not in hud or 'GetAttribute("Fuel")' not in hud:
        errors.append("Vehicle HUD does not display fuel")
    if 'label("Fuel", "FUEL 100%"' not in builder:
        errors.append("Permanent StarterGui HUD has no fuel gauge")
    return errors


def audit_real_avatar_clothing() -> List[str]:
    """Wardrobe outfits must apply actual Roblox classic shirt and pants assets."""
    errors: List[str] = []
    catalog = (SRC_DIR / "ReplicatedStorage" / "Shared" / "AvatarCatalog.luau").read_text(encoding="utf-8")
    avatar_service = (SRC_DIR / "ServerScriptService" / "AvatarCustomizationService.script.luau").read_text(encoding="utf-8")
    required_ids = (
        "ShirtAssetId = 398633584, PantsAssetId = 398634487",
        "ShirtAssetId = 144076358, PantsAssetId = 398633812",
        "ShirtAssetId = 6554200369, PantsAssetId = 129459077",
    )
    for asset_pair in required_ids:
        if asset_pair not in catalog:
            errors.append(f"Real clothing asset pair is missing from the wardrobe catalog: {asset_pair}")
    for required in (
        "humanoid:GetAppliedDescription()",
        "description.Shirt = outfitItem.ShirtAssetId",
        "description.Pants = outfitItem.PantsAssetId",
        "humanoid:ApplyDescriptionAsync(description)",
        "description:Destroy()",
    ):
        if required not in catalog:
            errors.append(f"AvatarCatalog does not apply real Roblox clothing correctly: {required}")
    if "ChestArmorFront" in catalog or "ArmGauntlet" in catalog or "ShinGreave" in catalog:
        errors.append("Legacy solid armor overlays still cover normal clothing on every outfit")
    role_uniform_pairs = (
        ("ShirtAssetId = 1090150851, PantsAssetId = 5614727422", "Police Duty Uniform"),
        ("ShirtAssetId = 9518232356, PantsAssetId = 129459077", "Paramedic Response Uniform"),
        ("ShirtAssetId = 13928692702, PantsAssetId = 129459077", "Mechanic Service Uniform"),
        ("ShirtAssetId = 13928529574, PantsAssetId = 129459077", "Delivery Driver Uniform"),
    )
    for asset_pair, label in role_uniform_pairs:
        if asset_pair not in catalog:
            errors.append(f"Verified real clothing pair is missing for {label}: {asset_pair}")
    for preset_id in ("PoliceDuty", "ParamedicDuty", "MechanicDuty", "DeliveryDuty"):
        if f'Id = "{preset_id}"' not in catalog:
            errors.append(f"Role-specific wardrobe preset is missing: {preset_id}")
    if "for i in range(1,13):" not in (ROOT_DIR / "tools" / "build_rbxlx.py").read_text(encoding="utf-8"):
        errors.append("Permanent wardrobe GUI does not have enough item cards for the expanded catalog")
    if "for i=1,12 do" not in (SRC_DIR / "StarterGui" / "CharacterCreatorAndWardrobeUI.client.luau").read_text(encoding="utf-8"):
        errors.append("Wardrobe client does not bind all permanent item cards")
    wardrobe_client = (SRC_DIR / "StarterGui" / "CharacterCreatorAndWardrobeUI.client.luau").read_text(encoding="utf-8")
    for required in (
        "Players:CreateHumanoidModelFromDescriptionAsync(description,Enum.HumanoidRigType.R15)",
        "local previewQueue={}",
        "slot.PreviewVersion==job.Version",
        "task.wait(0.12)",
        'description.Shirt=item.ShirtAssetId',
        'description.Pants=item.PantsAssetId',
        "for i=1,12 do slots[i].Root.Visible=false",
    ):
        if required not in wardrobe_client:
            errors.append(f"Wardrobe preview is missing real clothing rendering or mobile-safe queue behavior: {required}")
    if "AvatarCatalog.ApplyLoadoutToCharacter(character, state.Loadout)" not in avatar_service:
        errors.append("Server avatar customization is not applying the selected clothing loadout")
    for required in (
        'local SpendCashFunction = ServerStorage:WaitForChild("SpendCashFunction") :: BindableFunction',
        'SpendCashFunction:Invoke(player, item.Price, "Avatar:" .. item.Id)',
        'if spent ~= true then',
    ):
        if required not in avatar_service:
            errors.append(f"Avatar shop is missing central wallet protection: {required}")
    if "setPlayerCash(player, cash - item.Price)" in avatar_service:
        errors.append("Avatar purchases must not directly edit the Cash attribute")
    return errors


def audit_persistent_vehicle_fuel() -> List[str]:
    """Fuel level follows the player's personal vehicle across respawns and sessions."""
    errors: List[str] = []
    data = (SRC_DIR / "ServerScriptService" / "PlayerDataService.script.luau").read_text(encoding="utf-8")
    vehicle = (SRC_DIR / "ServerScriptService" / "VehicleService.script.luau").read_text(encoding="utf-8")
    fuel = (SRC_DIR / "ServerScriptService" / "FuelService.script.luau").read_text(encoding="utf-8")
    for required in ("VehicleFuel: number", "VehicleFuel = 100", "raw.VehicleFuel", "copy.VehicleFuel = src.VehicleFuel", 'player:SetAttribute("VehicleFuel", profile.VehicleFuel)', 'player:GetAttribute("VehicleFuel")'):
        if required not in data:
            errors.append(f"Player profile is missing persistent fuel behavior: {required}")
    if 'vehicle:SetAttribute("Fuel", math.clamp(tonumber(player:GetAttribute("VehicleFuel")) or 100, 0, 100))' not in vehicle:
        errors.append("New personal vehicles must restore the saved fuel amount")
    for required in ('player:SetAttribute("VehicleFuel", CAPACITY)', 'owner:SetAttribute("VehicleFuel", math.floor(fuel))'):
        if required not in fuel:
            errors.append(f"Fuel changes are not synchronized to the persistent profile: {required}")
    return errors


def audit_vehicle_economy_persistence() -> List[str]:
    """Purchased cars, selected paint, upgrades, and their cash debits must use the saved profile."""
    errors: List[str] = []
    data = (SRC_DIR / "ServerScriptService" / "PlayerDataService.script.luau").read_text(encoding="utf-8")
    garage = (SRC_DIR / "ServerScriptService" / "GarageAndShopService.script.luau").read_text(encoding="utf-8")
    for field in ("EquippedVehicle", "SelectedPaint", "UnlockedVehicles", "Upgrades"):
        if field not in data:
            errors.append(f"Player profile is missing persistent vehicle field: {field}")
    for required in (
        "profile.EquippedVehicle = equipped",
        "profile.SelectedPaint = math.clamp",
        "profile.Upgrades.Engine = clampUpgrade",
        "profile.Upgrades.Armor = clampUpgrade",
        "profile.Upgrades.Nitro = clampUpgrade",
        "profile.Upgrades.Plow = clampUpgrade",
        "profile.Upgrades.Magnet = clampUpgrade",
        "player:SetAttribute(\"UnlockedVehicles\", getUnlockedListJson(profile.UnlockedVehicles))",
        "player:SetAttribute(\"DataLoaded\", true)",
        "playerStore:UpdateAsync(key",
    ):
        if required not in data:
            errors.append(f"PlayerDataService vehicle persistence path is incomplete: {required}")
    for required in (
        "SpendCashFunction:Invoke(player, cost, reason)",
        'UpdatePlayerDataEvent:Fire(player, "UpgradeTrack"',
        'UpdatePlayerDataEvent:Fire(player, "UnlockVehicle"',
        'UpdatePlayerDataEvent:Fire(player, "EquipVehicle"',
        'UpdatePlayerDataEvent:Fire(player, "SelectedPaint"',
    ):
        if required not in garage:
            errors.append(f"Garage purchase does not update the central persisted profile: {required}")
    if "player:SetAttribute(\"Cash\", currentCash - cost)" in garage:
        errors.append("Garage must not directly deduct cash outside the central wallet")
    return errors


def audit_cash_sanitization() -> List[str]:
    errors: List[str] = []
    data = (SRC_DIR / "ServerScriptService" / "PlayerDataService.script.luau").read_text(encoding="utf-8")
    economy = (SRC_DIR / "ServerScriptService" / "ChaosAndEconomyService.script.luau").read_text(encoding="utf-8")
    if "local MAX_CASH = 2000000000" not in data:
        errors.append("PlayerDataService must enforce the shared 2-billion cash ceiling")
    for required in ("profile.Cash = sanitizeCash(raw.Cash)", "profile.Cash = sanitizeCash(cashAttr)", "profile.Cash = sanitizeCash(v)", "SpendCashFunction.OnInvoke = function", 'player:GetAttribute("DataLoaded") ~= true', "dirtyFlags[player.UserId] = true", "loadFailedUsers[player.UserId] = true"):
        if required not in data:
            errors.append(f"PlayerDataService cash/persistence path is missing protection: {required}")
    if "usingInMemoryFallback = true" in data[data.find("local function loadPlayerProfile"):]:
        errors.append("A single player DataStore failure must not disable persistence for every player")
    if "(profile :: any)[keyOrTable] = value" in data:
        errors.append("External profile updates must not assign arbitrary profile fields")
    for required in (
        "profile.BankBalance = math.clamp(math.floor(tonumber(raw.BankBalance) or 0), 0, MAX_CASH)",
        "player:SetAttribute(\"BankBalance\", profile.BankBalance)",
        "BankTransferFunction.OnInvoke = function",
        "profile.BankBalance = bank",
    ):
        if required not in data:
            errors.append(f"Persistent bank balance is missing protection: {required}")
    bank = (SRC_DIR / "ServerScriptService" / "BankService.script.luau").read_text(encoding="utf-8")
    for required in (
        'player:GetAttribute("DataLoaded") ~= true',
        'humanoid.SeatPart',
        'MAX_INTERACTION_DISTANCE',
        'CollectionService:GetInstanceAddedSignal("RoleplayBankATM")',
        'direction ~= "Deposit" and direction ~= "Withdraw"',
    ):
        if required not in bank:
            errors.append(f"ATM transaction validation is missing: {required}")
    for required in (
        'player:GetAttribute("DataLoaded") ~= true',
        'tonumber(player:GetAttribute("CashMagnetMultiplier")) or 1',
        'multiplier = math.clamp(multiplier, 1, 2)',
        'amount = math.clamp(math.floor(amount * multiplier), 0, 100000)',
        'math.min(2000000000, current + amount)',
    ):
        if required not in economy:
            errors.append(f"Roleplay cash payout is missing profile or multiplier protection: {required}")
    garage = (SRC_DIR / "ServerScriptService" / "GarageAndShopService.script.luau").read_text(encoding="utf-8")
    if "Fallback direct attribute & leaderstats deduction" in garage:
        errors.append("Garage purchases must not bypass the central wallet debit")
    return errors


def audit_garage_purchase_security() -> List[str]:
    errors: List[str] = []
    garage = (SRC_DIR / "ServerScriptService" / "GarageAndShopService.script.luau").read_text(encoding="utf-8")
    for required in (
        "local function allowGarageMutation(player: Player): boolean",
        'player:GetAttribute("DataLoaded") ~= true',
        "GARAGE_MUTATION_INTERVAL = 0.25",
        "if not allowGarageMutation(player) then return false",
        "garageMutationTimes[player.UserId] = nil",
        "if player:GetAttribute(\"DataLoaded\") ~= true then return nil end",
    ):
        if required not in garage:
            errors.append(f"Garage purchase security is missing: {required}")
    if garage.count("if not allowGarageMutation(player) then return false") < 3:
        errors.append("Upgrade, vehicle, and paint mutations must share the request throttle")
    return errors


def audit_repair_remote_security() -> List[str]:
    errors: List[str] = []
    garage = (ROOT_DIR / "src/ServerScriptService/GarageAndShopService.script.luau").read_text(encoding="utf-8")
    vehicle = (ROOT_DIR / "src/ServerScriptService/VehicleService.script.luau").read_text(encoding="utf-8")
    if 'CollectionService:GetTagged("MechanicPad")' not in garage:
        errors.append("Garage repair requests must validate against tagged mechanic pads")
    if "isPlayerAtMechanicBay(player, vehicleModel)" not in garage:
        errors.append("Garage repair handler is missing mechanic-pad proximity validation")
    if "RepairVehicleRemote.OnServerEvent:Connect" in vehicle:
        errors.append("VehicleService must not expose a second unvalidated repair remote handler")
    return errors


def audit_vehicle_remote_security() -> List[str]:
    errors: List[str] = []
    vehicle = (SRC_DIR / "ServerScriptService" / "VehicleService.script.luau").read_text(encoding="utf-8")
    for required in (
        "local lastVehicleEnterAt: { [number]: number } = {}",
        "local VEHICLE_ENTER_COOLDOWN = 0.4",
        "if player.Parent ~= Players or player:GetAttribute(\"DataLoaded\") ~= true then return end",
        'CollectionService:HasTag(targetModel, "Vehicle")',
        "targetModel:IsDescendantOf(Workspace)",
        "veh:IsDescendantOf(Workspace)",
        "lastVehicleEnterAt[player.UserId] = nil",
    ):
        if required not in vehicle:
            errors.append(f"Vehicle interaction is missing server-side protection: {required}")
    return errors


def audit_profile_initialization() -> List[str]:
    errors: List[str] = []
    data = (SRC_DIR / "ServerScriptService" / "PlayerDataService.script.luau").read_text(encoding="utf-8")
    for required in (
        "local initializingPlayers: { [number]: boolean } = {}",
        "if player.Parent ~= Players or activeProfiles[userId] or initializingPlayers[userId] then",
        "initializingPlayers[userId] = true",
        "initializingPlayers[userId] = nil",
        "if player.Parent ~= Players then",
    ):
        if required not in data:
            errors.append(f"Player profile initialization is missing duplicate-load protection: {required}")
    return errors


def audit_city_rp_vehicle_presentation() -> List[str]:
    """Check only player-facing labels, not compatibility aliases or internal identifiers."""
    errors: List[str] = []
    garage = (SRC_DIR / "ServerScriptService" / "GarageAndShopService.script.luau").read_text(encoding="utf-8")
    catalog = (SRC_DIR / "ReplicatedStorage" / "Shared" / "VehicleCatalog.luau").read_text(encoding="utf-8")
    shop = (SRC_DIR / "StarterGui" / "SpeedShopUI.client.luau").read_text(encoding="utf-8")
    legacy_terms = ("HELLFIRE", "RAMMER", "CRUSHER", "GOLIATH DOZER", "DEMOLITION", "CHAOS MAGNET", "DESTRUCTION")
    visible_value = re.compile(r'\b(?:DisplayName|Tagline|Category|name|tier)\s*=\s*"([^"]+)"')
    for label, source in (("garage catalog", garage), ("shared vehicle catalog", catalog), ("shop UI", shop)):
        for value in visible_value.findall(source):
            for legacy in legacy_terms:
                if legacy.lower() in value.lower():
                    errors.append(f"{label} exposes legacy player-facing wording: {value}")
    for required in ("SPARK COMPACT", "CRUISER V8 SEDAN", "APEX SPORT GT", "RANCH UTILITY PICKUP", "TITAN XL 6X6", "GOLIATH WORK VEHICLE"):
        if required not in garage or required not in catalog:
            errors.append(f"City RP vehicle display name is inconsistent or missing: {required}")
    if 'name="FRONT UTILITY"' not in shop or 'name="SERVICE BONUS"' not in shop:
        errors.append("Shop upgrade labels are not aligned with city service gameplay")
    return errors


def audit_permanent_gui_bindings() -> Tuple[int, List[str]]:
    """Prevent regressions to runtime-created UI; all primary interfaces must be prebuilt."""
    builder_path = ROOT_DIR / "tools/build_rbxlx.py"
    builder = builder_path.read_text(encoding="utf-8")
    required_builders = {
        "make_hud_gui_xml": "RancakaraCityRPHUD",
        "make_jobs_gui_xml": "RancakaraJobsGui",
        "make_garage_gui_xml": "WorldOfDestructionShopGui",
        "make_touch_controls_gui_xml": "WorldOfDestructionTouchGui",
        "make_wardrobe_gui_xml": "WorldOfDestructionWardrobeGui",
        "make_camera_fx_gui_xml": "WorldOfDestructionFXGui",
    }
    errors: List[str] = []
    for helper, gui_name in required_builders.items():
        if f"def {helper}(" not in builder:
            errors.append(f"Permanent GUI builder '{helper}' is missing")
        if gui_name not in builder:
            errors.append(f"Permanent GUI root '{gui_name}' is missing from the builder")
        if helper + "(ref)" not in builder:
            errors.append(f"Permanent GUI '{helper}' is not included in StarterGui build list")

    gui_sources = sorted((SRC_DIR / "StarterGui").glob("*.luau"))
    gui_sources += sorted((SRC_DIR / "StarterPlayer" / "StarterPlayerScripts").glob("*.luau"))
    gui_classes = (
        "ScreenGui", "Frame", "TextButton", "TextLabel", "TextBox",
        "ImageButton", "ImageLabel", "ViewportFrame", "ScrollingFrame",
        "UIScale", "UICorner", "UIStroke", "UIGridLayout", "UIListLayout",
        "UIPadding",
    )
    pattern = re.compile(
        r"Instance\.new\(\s*['\"](" + "|".join(gui_classes) + r")['\"]\s*\)"
    )
    for path in gui_sources:
        raw = path.read_text(encoding="utf-8")
        for match in pattern.finditer(raw):
            line = raw[:match.start()].count("\\n") + 1
            errors.append(
                f"{path.relative_to(ROOT_DIR)}:{line} creates GUI class "
                f"{match.group(1)} at runtime; add it to the permanent builder"
            )

    return len(required_builders), errors






def audit_roleplay_driving_not_arcade() -> List[str]:
    errors: List[str] = []
    vehicle = (SRC_DIR / "StarterPlayer" / "StarterPlayerScripts" / "VehicleClientController.client.luau").read_text(encoding="utf-8")
    for retired in ("BOOST_SPEED_MULTIPLIER", "VehicleNitroAction", "fireStuntToServer", "checkNearMisses", "IsBoosting", "NitroFuel"):
        if retired in vehicle:
            errors.append(f"Vehicle controller still contains retired arcade mechanic: {retired}")
    for required in ("Enum.KeyCode.Space", "local effectiveTopSpeed = maxSpeed * healthFactor", "local targetFov = BASE_FOV + speedRatio * SPEED_FOV_ADD"):
        if required not in vehicle:
            errors.append(f"Roleplay driving controller is missing: {required}")
    return errors



def audit_gta_style_control_parity() -> List[str]:
    errors: List[str] = []
    onfoot = (SRC_DIR / "StarterPlayer" / "StarterPlayerScripts" / "OnFootController.client.luau").read_text(encoding="utf-8")
    cross = (SRC_DIR / "StarterPlayer" / "StarterPlayerScripts" / "CrossPlatformController.client.luau").read_text(encoding="utf-8")
    vehicle = (SRC_DIR / "StarterPlayer" / "StarterPlayerScripts" / "VehicleClientController.client.luau").read_text(encoding="utf-8")
    readme = (ROOT_DIR / "README.md").read_text(encoding="utf-8")
    if "Enum.KeyCode.F, Enum.KeyCode.ButtonY" not in onfoot:
        errors.append("On-foot vehicle entry must use F on PC and retain gamepad entry")
    if "input.KeyCode == Enum.KeyCode.F and isPlayerSeated()" not in cross:
        errors.append("PC F key must exit a vehicle while seated")
    if "Enum.KeyCode.E" in onfoot:
        errors.append("E must remain available for ProximityPrompt/world interactions")
    for required in ("Enum.KeyCode.W", "Enum.KeyCode.A", "Enum.KeyCode.S", "Enum.KeyCode.D", "Enum.KeyCode.Space", "Enum.KeyCode.L"):
        if required not in vehicle:
            errors.append(f"Vehicle PC control mapping is missing: {required}")
    for required in ("F to enter/exit", "E for world interaction", "native touch joystick", "accelerator, brake"):
        if required.lower() not in readme.lower():
            errors.append(f"README control guide is missing: {required}")
    return errors



def audit_vehicle_damage_security() -> List[str]:
    errors: List[str] = []
    vehicle = (SRC_DIR / "ServerScriptService" / "VehicleService.script.luau").read_text(encoding="utf-8")
    for required in (
        "local VEHICLE_DAMAGE_REQUEST_COOLDOWN = 1.0",
        'seat.Occupant ~= humanoid',
        'typeof(amount) ~= "number"',
        'amount == math.huge',
        "math.clamp(math.floor(amount + 0.5), 1, 18)",
    ):
        if required not in vehicle:
            errors.append(f"VehicleDamage remote is missing server validation: {required}")
    return errors


def audit_monetization_security() -> List[str]:
    errors: List[str] = []
    monetization = (SRC_DIR / "ServerScriptService" / "MonetizationService.script.luau").read_text(encoding="utf-8")
    avatar = (SRC_DIR / "ServerScriptService" / "AvatarCustomizationService.script.luau").read_text(encoding="utf-8")
    catalog = (SRC_DIR / "ReplicatedStorage" / "Shared" / "AvatarCatalog.luau").read_text(encoding="utf-8")

    # Paid grants in production must never be triggered by placeholder IDs.
    if not re.search(r"if RunService:IsStudio\(\) then[\s\S]{0,180}applyGamePassBenefits", monetization):
        errors.append("GamePass sandbox grants must be restricted to Roblox Studio")
    if not re.search(r"if RunService:IsStudio\(\) then[\s\S]{0,180}executeDevProductGrant", monetization):
        errors.append("Developer Product sandbox grants must be restricted to Roblox Studio")
    if "elseif passEntry.PassId > 0 then" not in monetization or "elseif prodEntry.ProductId > 0 then" not in monetization:
        errors.append("Live Robux purchases must require configured positive asset IDs")
    if "return Enum.ProductPurchaseDecision.NotProcessedYet" not in monetization:
        errors.append("Unresolved developer product receipts must remain pending")
    if "Robux avatar purchases are temporarily unavailable" not in avatar:
        errors.append("Avatar Robux purchases must remain disabled until receipt processing is connected")
    if "item.ProductId <= 0" in avatar or "bundle.ProductId <= 0" in avatar:
        errors.append("Placeholder avatar product IDs must not unlock paid items")
    if "ProductId = 0" not in catalog:
        errors.append("Expected placeholder product IDs should remain explicit until configured")
    return errors


def main() -> int:
    print("=" * 72)
    print("  RANCAKARA CITY RP v1.0 — AUTOMATED QA & INTEGRATION VERIFIER")
    print("=" * 72)

    missing_files: List[str] = []
    for rel in EXPECTED_LUAU_FILES + EXPECTED_DOC_FILES:
        full = ROOT_DIR / rel
        if not full.exists():
            missing_files.append(rel)

    if missing_files:
        print("\n[FAIL] Missing expected files:")
        for m in missing_files:
            print(f"  - {m}")
        return 1
    else:
        print(f"[PASS] All {len(EXPECTED_LUAU_FILES)} required Luau scripts and {len(EXPECTED_DOC_FILES)} documentation files exist.")

    # Check syntax on every .luau file in src/
    all_luau_files = sorted(SRC_DIR.rglob("*.luau"))
    syntax_failures = 0
    total_lines = 0

    for path in all_luau_files:
        rel = path.relative_to(ROOT_DIR)
        lines = len(path.read_text(encoding="utf-8").splitlines())
        total_lines += lines
        errs = check_luau_syntax(path)
        if errs:
            syntax_failures += 1
            print(f"[FAIL] {rel} ({lines} lines):")
            for e in errs:
                print(f"       -> {e}")
        else:
            print(f"[PASS] {str(rel):<68} ({lines:>4} lines)")

    # Check Remote consistency
    remotes_path = ROOT_DIR / "src/ReplicatedStorage/Shared/Remotes.luau"
    shared_remotes = extract_remotes_from_shared(remotes_path)
    referenced_remotes, remote_warnings = audit_remote_references(all_luau_files, shared_remotes)
    total_enum_refs, invalid_enums = audit_enum_values(all_luau_files)
    vehicle_presentation_errors = audit_city_rp_vehicle_presentation()
    permanent_gui_count, gui_errors = audit_permanent_gui_bindings()
    repair_errors = audit_repair_remote_security()
    purchase_errors = audit_garage_purchase_security()
    cash_errors = audit_cash_sanitization()
    job_errors = audit_roleplay_job_security()
    police_errors = audit_police_roleplay_security()
    medical_errors = audit_medical_roleplay_security()
    arrest_errors = audit_police_arrest_and_jail()
    vehicle_errors = audit_vehicle_remote_security()
    profile_init_errors = audit_profile_initialization()
    monetization_errors = audit_monetization_security()
    vehicle_damage_errors = audit_vehicle_damage_security()
    progression_source_errors = audit_roleplay_progression_sources()
    progression_load_errors = audit_progression_load_order()
    fuel_errors = audit_vehicle_fuel_rp()
    persistent_fuel_errors = audit_persistent_vehicle_fuel()
    avatar_clothing_errors = audit_real_avatar_clothing()
    vehicle_persistence_errors = audit_vehicle_economy_persistence()
    control_parity_errors = audit_gta_style_control_parity()
    roleplay_driving_errors = audit_roleplay_driving_not_arcade()

    print("-" * 72)
    print(f"  Total Luau Scripts Verified : {len(all_luau_files)}")
    print(f"  Total Lines of Luau Code    : {total_lines:,}")
    print(f"  Registered Shared Remotes   : {len(shared_remotes)}")
    print(f"  Cross-Script Remote Calls   : {len(referenced_remotes)}")
    print(f"  Verified Roblox Enum.* Refs : {total_enum_refs} (Invalid: {len(invalid_enums)})")
    print(f"  Permanent GUI Builders      : {permanent_gui_count} (Runtime GUI creation errors: {len(gui_errors)})")

    if roleplay_driving_errors:
        for error in roleplay_driving_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Arcade nitro/stunt/near-miss systems are disabled in the RP driving controller.")

    if control_parity_errors:
        for error in control_parity_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] GTA-style PC vehicle entry/exit and cross-platform control guide are present.")

    if progression_source_errors:
        for error in progression_source_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] XP progression is tied to verified roleplay job completions.")

    if progression_load_errors:
        for error in progression_load_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Progression waits for restored profile data before initializing or accepting job XP.")

    if vehicle_presentation_errors:
        for error in vehicle_presentation_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Vehicle catalog and shop labels follow City RP presentation.")

    if fuel_errors:
        for error in fuel_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Fuel system, station prompts, and permanent HUD gauge are connected.")

    if persistent_fuel_errors:
        for error in persistent_fuel_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Personal vehicle fuel is persisted and restored on respawn.")

    if avatar_clothing_errors:
        for error in avatar_clothing_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Wardrobe outfits apply real Roblox classic shirts and pants without solid armor overlays.")

    if vehicle_persistence_errors:
        for error in vehicle_persistence_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Vehicle unlocks, selection, paint, upgrades, and cash debits are connected to persistent profile storage.")

    if gui_errors:
        for error in gui_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] All primary interfaces are permanent StarterGui objects; no runtime GUI construction found.")

    if job_errors:
        for error in job_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Roleplay jobs require loaded data, throttle requests, and guard completion against duplicates.")

    if police_errors:
        for error in police_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Police detention, release, citations, and movement locks are role-gated and server-validated.")

    if arrest_errors:
        for error in arrest_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Police arrest requires prior detention and uses a timed, precinct-based jail lifecycle.")

    if medical_errors:
        for error in medical_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Hospital treatment and paramedic patient care are role-gated, proximity-checked, and server-owned.")

    if cash_errors:
        for error in cash_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Player cash is finite, non-negative, and capped consistently across persistence and payouts.")

    if purchase_errors:
        for error in purchase_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Garage mutations require loaded profiles and share anti-spam throttling.")

    if repair_errors:
        for error in repair_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Vehicle repair remotes require mechanic-pad proximity validation.")

    if vehicle_errors:
        for error in vehicle_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Vehicle entry is throttled and accepts only tagged Workspace vehicles.")

    if vehicle_damage_errors:
        for error in vehicle_damage_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Client vehicle damage reports require the owner in the driver seat, finite values, 18-point cap, and 1-second server cooldown.")

    if monetization_errors:
        for error in monetization_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Robux sandbox grants are Studio-only; live purchases require configured IDs and unresolved receipts stay pending.")

    if profile_init_errors:
        for error in profile_init_errors:
            print(f"  [FAIL] {error}")
        return 1
    else:
        print("  [PASS] Player profiles cannot initialize twice during server startup.")

    if invalid_enums:
        for inv in invalid_enums:
            print(f"  [FAIL] {inv}")
        return 1
    else:
        print("  [PASS] Zero invalid Enum.* values across all Luau scripts!")

    if remote_warnings:
        for w in remote_warnings:
            print(f"  [WARN] {w}")
    else:
        print("  [PASS] 100% RemoteEvent / RemoteFunction consistency across Client & Server!")

    print("=" * 72)
    if syntax_failures > 0:
        print(f"VERIFICATION FAILED: {syntax_failures} script(s) had syntax errors.")
        return 1

    print("VERIFICATION PASSED: All Rancakara City RP v1.0 checks succeeded!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
