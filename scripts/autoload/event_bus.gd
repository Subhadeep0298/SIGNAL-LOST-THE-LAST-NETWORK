## Global signal hub so systems stay decoupled.
extends Node

signal flag_set(flag: String)
signal inventory_changed
signal storage_changed
signal item_collected(item_id: String, count: int)
signal device_built(blueprint_id: String)
signal tech_researched(tech_id: String)
signal mission_started(mission_id: String)
signal mission_updated(mission_id: String)
signal mission_completed(mission_id: String)
signal objective_changed
signal power_changed
signal power_outage
## Emitted every simulated second for live readouts (no state change).
signal power_tick
signal network_changed
signal link_established(link_id: String)
signal weather_changed(state: String)
signal stats_changed
signal dialogue_started(dialogue_id: String)
signal dialogue_finished(dialogue_id: String)
signal toast(text: String, kind: String)
signal journal_added(entry_id: String)
signal interact_target_changed(target: Node)
signal game_loaded
signal chapter_completed(chapter: int)
signal cosmetics_changed
signal npcs_changed
signal npc_recruited(npc_id: String)
## Lab annex (0.6).
signal labs_changed
signal lab_project_completed(project_id: String, stats: Dictionary)
signal module_made(item_id: String)
signal area_entered(area_id: String)
signal contracts_changed
signal contract_completed(contract_id: String)
## Field scanner state changed (recording, identification, bearings, sources).
signal rf_changed
signal skills_changed
signal crew_changed
