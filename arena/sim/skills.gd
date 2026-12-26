extends RefCounted
# All game content lives here as plain data: classes, skills, enemies, the world
# layout, shops and quests. This file is generated from a table, so every skill
# has the same fields. To tune a skill, change its numbers here.
#
# Skill fields
#   shape      "circle" | "cone" | "line" | "ring" | "none" (no telegraph: buffs and heals)
#   windup     seconds the telegraph shows on the ground before it lands
#   at_target  true = lands at the aimed point, false = starts from the caster
#   blink      teleport to the aimed point first
#   fan        several copies spread in an arc;  scatter  several copies around the target
#   stun       seconds enemies hit cannot act;   leech    share of damage returned as healing
#   heal       share of maximum health restored; buff     a timed bonus (damage, haste, guard, speed, regen)
#   anim       which animation the character plays (see ANIMS in view3d/world_view.gd)

const DEFS: Dictionary = {
	# ---- Mage ----
	"mage_1": {"name": "Ember Slash", "shape": "cone", "windup": 0.14, "damage": 14.0, "cooldown": 0.36, "anim": "slice", "knockback": 140.0, "radius": 125.0, "half_angle": 0.8, "recover": 0.04, "text": "Quick arc of flame in front of you."},
	"mage_2": {"name": "Emberbolt", "shape": "line", "windup": 0.28, "damage": 24.0, "cooldown": 1.6, "anim": "shoot", "knockback": 220.0, "length": 460.0, "width": 34.0, "recover": 0.04, "text": "A bolt that pierces everything in a line."},
	"mage_3": {"name": "Flame Burst", "shape": "circle", "windup": 0.55, "damage": 40.0, "cooldown": 5.0, "anim": "raise", "knockback": 260.0, "recover": 0.0, "radius": 95.0, "at_target": true, "cast_range": 340.0, "text": "Explosion at the target point."},
	"mage_4": {"name": "Ember Nova", "shape": "circle", "windup": 0.4, "damage": 30.0, "cooldown": 8.0, "anim": "spin", "knockback": 420.0, "radius": 165.0, "recover": 0.04, "text": "Blast around you that throws enemies back."},
	"mage_5": {"name": "Blink", "shape": "circle", "windup": 0.05, "damage": 15.0, "cooldown": 7.0, "anim": "use", "blink": true, "cast_range": 300.0, "radius": 90.0, "recover": 0.04, "text": "Teleport to the target point, scorching where you land."},
	"mage_6": {"name": "Fire Wall", "shape": "line", "windup": 0.6, "damage": 45.0, "cooldown": 9.0, "anim": "long", "length": 520.0, "width": 70.0, "recover": 0.04, "text": "A wide wall of fire."},
	"mage_7": {"name": "Meteor Shower", "shape": "circle", "windup": 0.8, "damage": 32.0, "cooldown": 14.0, "anim": "long", "scatter": {"count": 5, "radius": 180.0}, "radius": 85.0, "at_target": true, "cast_range": 380.0, "recover": 0.04, "text": "Five meteors fall around the target point."},
	"mage_8": {"name": "Ember Shield", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 16.0, "anim": "cheer", "buff": {"stat": "guard", "value": 0.5, "time": 6.0}, "recover": 0.04, "text": "Take 50% less damage for 6 seconds."},
	"mage_9": {"name": "Flame Lance", "shape": "line", "windup": 0.5, "damage": 85.0, "cooldown": 12.0, "anim": "shoot", "knockback": 300.0, "length": 700.0, "width": 46.0, "recover": 0.04, "text": "A long, heavy piercing lance."},
	"mage_10": {"name": "Inferno", "shape": "circle", "windup": 1.1, "damage": 140.0, "cooldown": 28.0, "anim": "raise", "knockback": 500.0, "radius": 260.0, "recover": 0.04, "text": "Huge eruption around you."},
	# ---- Paladin ----
	"paladin_1": {"name": "Holy Strike", "shape": "cone", "windup": 0.16, "damage": 15.0, "cooldown": 0.42, "anim": "slash1", "knockback": 120.0, "radius": 120.0, "half_angle": 0.7, "recover": 0.04, "text": "Sword swing in front of you."},
	"paladin_2": {"name": "Shield Bash", "shape": "cone", "windup": 0.22, "damage": 18.0, "cooldown": 4.0, "anim": "block", "stun": 1.2, "knockback": 260.0, "radius": 100.0, "half_angle": 0.6, "recover": 0.04, "text": "Bash that stuns for 1.2 seconds."},
	"paladin_3": {"name": "Consecrate", "shape": "circle", "windup": 0.5, "damage": 26.0, "cooldown": 7.0, "anim": "chop1", "radius": 150.0, "recover": 0.04, "text": "Holy ground erupts around you."},
	"paladin_4": {"name": "Lay on Hands", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 14.0, "anim": "cheer", "heal": 0.35, "recover": 0.04, "text": "Heal 35% of your health."},
	"paladin_5": {"name": "Judgement", "shape": "circle", "windup": 0.5, "damage": 42.0, "cooldown": 6.0, "anim": "raise", "radius": 80.0, "at_target": true, "cast_range": 300.0, "recover": 0.04, "text": "Light strikes the target point."},
	"paladin_6": {"name": "Divine Guard", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 18.0, "anim": "block", "buff": {"stat": "guard", "value": 0.6, "time": 5.0}, "recover": 0.04, "text": "Take 60% less damage for 5 seconds."},
	"paladin_7": {"name": "Hammer Throw", "shape": "line", "windup": 0.3, "damage": 36.0, "cooldown": 5.0, "anim": "throw", "stun": 0.6, "length": 420.0, "width": 40.0, "recover": 0.04, "text": "Thrown hammer that stuns briefly."},
	"paladin_8": {"name": "Charge", "shape": "circle", "windup": 0.1, "damage": 30.0, "cooldown": 9.0, "anim": "slash1", "blink": true, "cast_range": 280.0, "stun": 0.8, "radius": 100.0, "recover": 0.04, "text": "Rush to the target point and stun."},
	"paladin_9": {"name": "Holy Wrath", "shape": "ring", "windup": 0.7, "damage": 60.0, "cooldown": 14.0, "anim": "spin", "inner": 60.0, "radius": 260.0, "recover": 0.04, "text": "A ring of light bursts outward."},
	"paladin_10": {"name": "Avenging Light", "shape": "circle", "windup": 0.9, "damage": 110.0, "cooldown": 30.0, "anim": "cheer", "heal": 0.25, "radius": 240.0, "recover": 0.04, "text": "Massive blast that also heals you 25%."},
	# ---- Ranger ----
	"ranger_1": {"name": "Quick Shot", "shape": "line", "windup": 0.14, "damage": 13.0, "cooldown": 0.38, "anim": "bow", "length": 520.0, "width": 22.0, "recover": 0.04, "text": "Fast arrow."},
	"ranger_2": {"name": "Power Shot", "shape": "line", "windup": 0.45, "damage": 38.0, "cooldown": 3.5, "anim": "bow", "knockback": 260.0, "length": 700.0, "width": 30.0, "recover": 0.04, "text": "Heavy arrow with knockback."},
	"ranger_3": {"name": "Multishot", "shape": "line", "windup": 0.3, "damage": 18.0, "cooldown": 5.0, "anim": "bow", "fan": {"count": 3, "spread": 0.5}, "length": 480.0, "width": 22.0, "recover": 0.04, "text": "Three arrows in a fan."},
	"ranger_4": {"name": "Tumble", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 6.0, "anim": "use", "blink": true, "cast_range": 260.0, "buff": {"stat": "speed", "value": 0.3, "time": 3.0}, "recover": 0.04, "text": "Roll to the target point and move faster for 3 seconds."},
	"ranger_5": {"name": "Arrow Rain", "shape": "circle", "windup": 0.8, "damage": 48.0, "cooldown": 9.0, "anim": "bow", "radius": 130.0, "at_target": true, "cast_range": 420.0, "recover": 0.04, "text": "Arrows rain on the target area."},
	"ranger_6": {"name": "Snare Trap", "shape": "circle", "windup": 0.6, "damage": 14.0, "cooldown": 10.0, "anim": "throw", "stun": 2.0, "radius": 80.0, "at_target": true, "cast_range": 300.0, "recover": 0.04, "text": "Trap that stuns for 2 seconds."},
	"ranger_7": {"name": "Hawk Eye", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 20.0, "anim": "cheer", "buff": {"stat": "damage", "value": 0.4, "time": 8.0}, "recover": 0.04, "text": "Deal 40% more damage for 8 seconds."},
	"ranger_8": {"name": "Piercing Volley", "shape": "line", "windup": 0.4, "damage": 22.0, "cooldown": 10.0, "anim": "bow", "fan": {"count": 5, "spread": 0.8}, "length": 560.0, "width": 20.0, "recover": 0.04, "text": "Five arrows in a wide fan."},
	"ranger_9": {"name": "Explosive Arrow", "shape": "circle", "windup": 0.5, "damage": 75.0, "cooldown": 12.0, "anim": "bow", "knockback": 400.0, "radius": 120.0, "at_target": true, "cast_range": 460.0, "recover": 0.04, "text": "Arrow that explodes on landing."},
	"ranger_10": {"name": "Storm of Arrows", "shape": "circle", "windup": 0.7, "damage": 40.0, "cooldown": 26.0, "anim": "bow", "scatter": {"count": 8, "radius": 240.0}, "radius": 90.0, "at_target": true, "cast_range": 460.0, "recover": 0.04, "text": "Eight volleys carpet the area."},
	# ---- Assassin ----
	"assassin_1": {"name": "Twin Slash", "shape": "cone", "windup": 0.1, "damage": 11.0, "cooldown": 0.28, "anim": "dual", "radius": 105.0, "half_angle": 0.75, "recover": 0.04, "text": "Very fast dual slash."},
	"assassin_2": {"name": "Backstab", "shape": "cone", "windup": 0.18, "damage": 34.0, "cooldown": 3.0, "anim": "stab", "radius": 90.0, "half_angle": 0.45, "recover": 0.04, "text": "Narrow, heavy stab."},
	"assassin_3": {"name": "Shadowstep", "shape": "circle", "windup": 0.05, "damage": 20.0, "cooldown": 6.0, "anim": "use", "blink": true, "cast_range": 320.0, "radius": 80.0, "recover": 0.04, "text": "Teleport to the target point and strike."},
	"assassin_4": {"name": "Fan of Knives", "shape": "line", "windup": 0.2, "damage": 14.0, "cooldown": 5.0, "anim": "throw", "fan": {"count": 5, "spread": 1.6}, "length": 300.0, "width": 18.0, "recover": 0.04, "text": "Five knives thrown in a wide arc."},
	"assassin_5": {"name": "Smoke Bomb", "shape": "circle", "windup": 0.3, "damage": 10.0, "cooldown": 12.0, "anim": "throw", "stun": 1.5, "radius": 140.0, "recover": 0.04, "text": "Stun everything around you for 1.5 seconds."},
	"assassin_6": {"name": "Venom Strike", "shape": "cone", "windup": 0.2, "damage": 40.0, "cooldown": 7.0, "anim": "stab", "leech": 0.5, "radius": 110.0, "half_angle": 0.6, "recover": 0.04, "text": "Heal for half the damage dealt."},
	"assassin_7": {"name": "Adrenaline", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 18.0, "anim": "cheer", "buff": {"stat": "haste", "value": 0.4, "time": 6.0}, "recover": 0.04, "text": "Cooldowns 40% faster for 6 seconds."},
	"assassin_8": {"name": "Death Mark", "shape": "circle", "windup": 0.35, "damage": 70.0, "cooldown": 10.0, "anim": "throw", "radius": 70.0, "at_target": true, "cast_range": 260.0, "recover": 0.04, "text": "Precise strike at the target point."},
	"assassin_9": {"name": "Blade Dance", "shape": "circle", "windup": 0.25, "damage": 55.0, "cooldown": 11.0, "anim": "spin", "leech": 0.3, "radius": 150.0, "recover": 0.04, "text": "Spin of blades around you that heals."},
	"assassin_10": {"name": "Assassinate", "shape": "circle", "windup": 0.1, "damage": 160.0, "cooldown": 28.0, "anim": "stab", "blink": true, "cast_range": 360.0, "radius": 90.0, "recover": 0.04, "text": "Teleport and deliver a killing blow."},
	# ---- Bard ----
	"bard_1": {"name": "Chord Strike", "shape": "cone", "windup": 0.16, "damage": 12.0, "cooldown": 0.4, "anim": "slash1", "radius": 140.0, "half_angle": 0.6, "recover": 0.04, "text": "A cutting note in front of you."},
	"bard_2": {"name": "Discord", "shape": "line", "windup": 0.3, "damage": 22.0, "cooldown": 3.0, "anim": "shoot", "stun": 0.5, "length": 440.0, "width": 44.0, "recover": 0.04, "text": "Jarring line of sound that stuns briefly."},
	"bard_3": {"name": "Song of Vigor", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 10.0, "anim": "cheer", "heal": 0.2, "recover": 0.04, "text": "Heal 20% of your health."},
	"bard_4": {"name": "Crescendo", "shape": "ring", "windup": 0.5, "damage": 30.0, "cooldown": 7.0, "anim": "spin", "knockback": 300.0, "inner": 50.0, "radius": 200.0, "recover": 0.04, "text": "Ring of sound that pushes enemies away."},
	"bard_5": {"name": "Lullaby", "shape": "circle", "windup": 0.6, "damage": 8.0, "cooldown": 12.0, "anim": "raise", "stun": 2.5, "radius": 110.0, "at_target": true, "cast_range": 340.0, "recover": 0.04, "text": "Put enemies to sleep for 2.5 seconds."},
	"bard_6": {"name": "Battle Hymn", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 20.0, "anim": "cheer", "buff": {"stat": "damage", "value": 0.3, "time": 10.0}, "recover": 0.04, "text": "Deal 30% more damage for 10 seconds."},
	"bard_7": {"name": "Quickstep", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 14.0, "anim": "cheer", "buff": {"stat": "speed", "value": 0.4, "time": 6.0}, "recover": 0.04, "text": "Move 40% faster for 6 seconds."},
	"bard_8": {"name": "Shatter Note", "shape": "cone", "windup": 0.45, "damage": 58.0, "cooldown": 9.0, "anim": "shoot", "radius": 260.0, "half_angle": 0.5, "recover": 0.04, "text": "A long, narrow blast of sound."},
	"bard_9": {"name": "Encore", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 22.0, "anim": "cheer", "buff": {"stat": "haste", "value": 0.35, "time": 8.0}, "recover": 0.04, "text": "Cooldowns 35% faster for 8 seconds."},
	"bard_10": {"name": "Grand Finale", "shape": "circle", "windup": 1.0, "damage": 125.0, "cooldown": 30.0, "anim": "raise", "stun": 1.0, "radius": 280.0, "recover": 0.04, "text": "Deafening blast that stuns for 1 second."},
	# ---- Priest ----
	"priest_1": {"name": "Smite", "shape": "line", "windup": 0.2, "damage": 13.0, "cooldown": 0.42, "anim": "shoot", "length": 420.0, "width": 30.0, "recover": 0.04, "text": "Bolt of light."},
	"priest_2": {"name": "Holy Fire", "shape": "circle", "windup": 0.5, "damage": 30.0, "cooldown": 3.5, "anim": "raise", "radius": 85.0, "at_target": true, "cast_range": 360.0, "recover": 0.04, "text": "Fire from above at the target point."},
	"priest_3": {"name": "Heal", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 8.0, "anim": "cheer", "heal": 0.3, "recover": 0.04, "text": "Heal 30% of your health."},
	"priest_4": {"name": "Radiance", "shape": "circle", "windup": 0.4, "damage": 24.0, "cooldown": 7.0, "anim": "spin", "heal": 0.1, "radius": 150.0, "recover": 0.04, "text": "Burst of light that heals you 10%."},
	"priest_5": {"name": "Sanctuary", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 16.0, "anim": "block", "buff": {"stat": "guard", "value": 0.5, "time": 5.0}, "recover": 0.04, "text": "Take 50% less damage for 5 seconds."},
	"priest_6": {"name": "Divine Lance", "shape": "line", "windup": 0.45, "damage": 55.0, "cooldown": 8.0, "anim": "shoot", "length": 620.0, "width": 40.0, "recover": 0.04, "text": "Long piercing lance of light."},
	"priest_7": {"name": "Renew", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 14.0, "anim": "cheer", "buff": {"stat": "regen", "value": 0.06, "time": 8.0}, "recover": 0.04, "text": "Regenerate 6% health per second for 8 seconds."},
	"priest_8": {"name": "Banish", "shape": "circle", "windup": 0.5, "damage": 20.0, "cooldown": 12.0, "anim": "raise", "stun": 2.0, "radius": 100.0, "at_target": true, "cast_range": 360.0, "recover": 0.04, "text": "Stun enemies for 2 seconds."},
	"priest_9": {"name": "Holy Nova", "shape": "circle", "windup": 0.6, "damage": 70.0, "cooldown": 14.0, "anim": "spin", "heal": 0.15, "radius": 230.0, "recover": 0.04, "text": "Large blast around you that heals 15%."},
	"priest_10": {"name": "Judgement Day", "shape": "circle", "windup": 0.8, "damage": 55.0, "cooldown": 28.0, "anim": "long", "scatter": {"count": 6, "radius": 220.0}, "radius": 100.0, "at_target": true, "cast_range": 400.0, "recover": 0.04, "text": "Six pillars of light fall on the area."},
	# ---- Gladiator ----
	"gladiator_1": {"name": "Cleave", "shape": "cone", "windup": 0.16, "damage": 16.0, "cooldown": 0.45, "anim": "slice", "knockback": 160.0, "radius": 140.0, "half_angle": 1.0, "recover": 0.04, "text": "Very wide swing."},
	"gladiator_2": {"name": "Heavy Swing", "shape": "cone", "windup": 0.4, "damage": 38.0, "cooldown": 3.5, "anim": "chop", "knockback": 320.0, "radius": 160.0, "half_angle": 0.7, "recover": 0.04, "text": "Slow, crushing blow."},
	"gladiator_3": {"name": "Whirlwind", "shape": "circle", "windup": 0.3, "damage": 30.0, "cooldown": 6.0, "anim": "spin", "radius": 160.0, "recover": 0.04, "text": "Spin and hit everything around you."},
	"gladiator_4": {"name": "Leap", "shape": "circle", "windup": 0.15, "damage": 34.0, "cooldown": 8.0, "anim": "chop", "blink": true, "cast_range": 300.0, "knockback": 300.0, "radius": 120.0, "recover": 0.04, "text": "Jump to the target point and slam."},
	"gladiator_5": {"name": "War Cry", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 18.0, "anim": "cheer", "buff": {"stat": "damage", "value": 0.35, "time": 8.0}, "recover": 0.04, "text": "Deal 35% more damage for 8 seconds."},
	"gladiator_6": {"name": "Ground Slam", "shape": "line", "windup": 0.5, "damage": 50.0, "cooldown": 8.0, "anim": "chop", "stun": 0.8, "length": 380.0, "width": 110.0, "recover": 0.04, "text": "Shockwave along the ground that stuns."},
	"gladiator_7": {"name": "Bloodlust", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 20.0, "anim": "cheer", "buff": {"stat": "haste", "value": 0.3, "time": 8.0}, "recover": 0.04, "text": "Cooldowns 30% faster for 8 seconds."},
	"gladiator_8": {"name": "Execute", "shape": "cone", "windup": 0.3, "damage": 85.0, "cooldown": 10.0, "anim": "chop", "radius": 120.0, "half_angle": 0.5, "recover": 0.04, "text": "Narrow finishing blow."},
	"gladiator_9": {"name": "Earthshaker", "shape": "circle", "windup": 0.7, "damage": 75.0, "cooldown": 14.0, "anim": "spin", "stun": 1.2, "knockback": 450.0, "radius": 240.0, "recover": 0.04, "text": "Quake that stuns and throws enemies."},
	"gladiator_10": {"name": "Colossus Smash", "shape": "circle", "windup": 0.9, "damage": 170.0, "cooldown": 28.0, "anim": "chop", "knockback": 500.0, "radius": 150.0, "at_target": true, "cast_range": 220.0, "recover": 0.04, "text": "Devastating strike at the target point."},
	# ---- Spirit Master ----
	"spirit_master_1": {"name": "Spirit Bolt", "shape": "line", "windup": 0.18, "damage": 13.0, "cooldown": 0.4, "anim": "shoot", "length": 480.0, "width": 28.0, "recover": 0.04, "text": "Bolt of spirit energy."},
	"spirit_master_2": {"name": "Wisp Swarm", "shape": "line", "windup": 0.3, "damage": 16.0, "cooldown": 4.0, "anim": "shoot", "fan": {"count": 3, "spread": 0.6}, "length": 420.0, "width": 24.0, "recover": 0.04, "text": "Three wisps fly out in a fan."},
	"spirit_master_3": {"name": "Soul Drain", "shape": "circle", "windup": 0.5, "damage": 28.0, "cooldown": 6.0, "anim": "raise", "leech": 0.6, "radius": 90.0, "at_target": true, "cast_range": 320.0, "recover": 0.04, "text": "Heal for 60% of the damage dealt."},
	"spirit_master_4": {"name": "Spirit Walk", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 8.0, "anim": "use", "blink": true, "cast_range": 320.0, "buff": {"stat": "speed", "value": 0.3, "time": 3.0}, "recover": 0.04, "text": "Teleport and move faster for 3 seconds."},
	"spirit_master_5": {"name": "Haunt", "shape": "circle", "windup": 0.6, "damage": 18.0, "cooldown": 11.0, "anim": "raise", "stun": 1.8, "radius": 110.0, "at_target": true, "cast_range": 360.0, "recover": 0.04, "text": "Terrify enemies, stunning for 1.8 seconds."},
	"spirit_master_6": {"name": "Spirit Ward", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 16.0, "anim": "block", "buff": {"stat": "guard", "value": 0.45, "time": 6.0}, "recover": 0.04, "text": "Take 45% less damage for 6 seconds."},
	"spirit_master_7": {"name": "Phantom Ring", "shape": "ring", "windup": 0.6, "damage": 48.0, "cooldown": 9.0, "anim": "spin", "inner": 110.0, "radius": 280.0, "recover": 0.04, "text": "Ring of spirits. Safe right next to you."},
	"spirit_master_8": {"name": "Ancestral Fury", "shape": "none", "windup": 0.0, "damage": 0.0, "cooldown": 20.0, "anim": "cheer", "buff": {"stat": "damage", "value": 0.4, "time": 8.0}, "recover": 0.04, "text": "Deal 40% more damage for 8 seconds."},
	"spirit_master_9": {"name": "Soul Storm", "shape": "circle", "windup": 0.6, "damage": 38.0, "cooldown": 14.0, "anim": "long", "leech": 0.25, "scatter": {"count": 6, "radius": 200.0}, "radius": 85.0, "at_target": true, "cast_range": 400.0, "recover": 0.04, "text": "Six spirit blasts that heal you."},
	"spirit_master_10": {"name": "Spirit Bomb", "shape": "circle", "windup": 1.1, "damage": 150.0, "cooldown": 28.0, "anim": "raise", "radius": 200.0, "at_target": true, "cast_range": 420.0, "recover": 0.04, "text": "Enormous blast at the target point."},
	# ---- Enemies ----
	"slime_splash": {"name": "Splash", "shape": "circle", "windup": 0.7, "damage": 8.0, "cooldown": 2.2, "anim": "attack", "recover": 0.4, "knockback": 80.0, "radius": 85.0},
	"wolf_bite": {"name": "Bite", "shape": "cone", "windup": 0.6, "damage": 12.0, "cooldown": 1.5, "anim": "chop1", "recover": 0.35, "knockback": 120.0, "radius": 95.0, "half_angle": 0.65},
	"wisp_bolt": {"name": "Screech", "shape": "line", "windup": 0.85, "damage": 14.0, "cooldown": 2.6, "anim": "attack", "recover": 0.3, "knockback": 80.0, "length": 520.0, "width": 30.0},
	"wisp_orb": {"name": "Spit", "shape": "circle", "windup": 1.0, "damage": 16.0, "cooldown": 2.6, "anim": "attack", "recover": 0.3, "knockback": 80.0, "radius": 70.0, "at_target": true, "cast_range": 460.0},
	"wisp_dive": {"name": "Dive", "shape": "line", "windup": 0.9, "damage": 18.0, "cooldown": 2.6, "anim": "attack2", "recover": 0.5, "knockback": 160.0, "length": 420.0, "width": 46.0},
	"slime_leap": {"name": "Leap", "shape": "circle", "windup": 0.9, "damage": 12.0, "cooldown": 6.0, "anim": "attack", "recover": 0.5, "knockback": 140.0, "radius": 95.0, "at_target": true, "cast_range": 300.0},
	"wolf_lunge": {"name": "Lunge", "shape": "line", "windup": 0.7, "damage": 16.0, "cooldown": 5.0, "anim": "stab", "recover": 0.5, "knockback": 160.0, "length": 260.0, "width": 50.0},
	"brute_sweep": {"name": "Sweep", "shape": "cone", "windup": 0.9, "damage": 24.0, "cooldown": 6.0, "anim": "slice", "recover": 0.5, "knockback": 260.0, "radius": 190.0, "half_angle": 1.1},
	"brute_quake": {"name": "Grave Quake", "shape": "ring", "windup": 1.3, "damage": 30.0, "cooldown": 12.0, "anim": "spin", "recover": 0.6, "inner": 60.0, "radius": 300.0},
	"mage_bolt": {"name": "Bone Bolt", "shape": "circle", "windup": 1.0, "damage": 14.0, "cooldown": 2.4, "anim": "shoot", "recover": 0.3, "knockback": 60.0, "radius": 80.0, "at_target": true, "cast_range": 560.0},
	"mage_nova": {"name": "Death Nova", "shape": "circle", "windup": 1.1, "damage": 20.0, "cooldown": 8.0, "anim": "raise", "recover": 0.5, "knockback": 300.0, "radius": 170.0},
	"stalker_stab": {"name": "Backstab", "shape": "cone", "windup": 0.45, "damage": 14.0, "cooldown": 1.6, "anim": "stab", "recover": 0.3, "knockback": 80.0, "radius": 95.0, "half_angle": 0.6},
	"stalker_knife": {"name": "Knives", "shape": "line", "windup": 0.7, "damage": 10.0, "cooldown": 5.0, "anim": "throw", "recover": 0.2, "length": 360.0, "width": 26.0},
	"boss_breath": {"name": "Ember Breath", "shape": "circle", "windup": 0.8, "damage": 22.0, "cooldown": 0.0, "anim": "attack", "recover": 0.2, "knockback": 120.0, "radius": 95.0, "at_target": true, "cast_range": 1200.0},
	"brute_slam": {"name": "Slam", "shape": "circle", "windup": 1.0, "damage": 28.0, "cooldown": 2.8, "anim": "chop", "recover": 0.6, "knockback": 380.0, "radius": 140.0},
	"boss_circle": {"name": "Falling Ember", "shape": "circle", "windup": 0.95, "damage": 26.0, "cooldown": 0.0, "anim": "attack", "recover": 0.4, "knockback": 200.0, "radius": 110.0, "at_target": true, "cast_range": 900.0},
	"boss_line": {"name": "Tail Lash", "shape": "line", "windup": 1.1, "damage": 24.0, "cooldown": 0.0, "anim": "attack", "recover": 0.4, "knockback": 200.0, "length": 900.0, "width": 70.0},
	"boss_ring": {"name": "Hollow Ring", "shape": "ring", "windup": 1.35, "damage": 34.0, "cooldown": 0.0, "anim": "attack2", "recover": 0.5, "inner": 135.0, "radius": 470.0},
	"boss_cone": {"name": "Wing Sweep", "shape": "cone", "windup": 1.0, "damage": 30.0, "cooldown": 0.0, "anim": "attack2", "recover": 0.5, "knockback": 420.0, "radius": 380.0, "half_angle": 1.0},
}

# The eight classes. "skills" lists the ten skill ids in hotbar order.
const CLASS_ORDER: Array = ["mage", "paladin", "ranger", "assassin", "bard", "priest", "gladiator", "spirit_master"]
const CLASSES: Dictionary = {
	"mage": {"name": "Mage", "model": "Mage", "weapon": "Staff", "hp": 110.0, "speed": 265.0, "desc": "Emberlight caster. Big area damage from range, fragile up close.", "skills": ["mage_1", "mage_2", "mage_3", "mage_4", "mage_5", "mage_6", "mage_7", "mage_8", "mage_9", "mage_10"]},
	"paladin": {"name": "Paladin", "model": "Knight", "weapon": "Sword", "hp": 160.0, "speed": 245.0, "desc": "Armoured holy warrior. Tough, stuns enemies and heals itself.", "skills": ["paladin_1", "paladin_2", "paladin_3", "paladin_4", "paladin_5", "paladin_6", "paladin_7", "paladin_8", "paladin_9", "paladin_10"]},
	"ranger": {"name": "Ranger", "model": "Rogue", "weapon": "Crossbow", "hp": 115.0, "speed": 280.0, "desc": "Long-range archer. Fast, with volleys and traps.", "skills": ["ranger_1", "ranger_2", "ranger_3", "ranger_4", "ranger_5", "ranger_6", "ranger_7", "ranger_8", "ranger_9", "ranger_10"]},
	"assassin": {"name": "Assassin", "model": "Rogue_Hooded", "weapon": "Daggers", "hp": 105.0, "speed": 295.0, "desc": "Fast melee killer. Teleports in, bursts, heals from damage.", "skills": ["assassin_1", "assassin_2", "assassin_3", "assassin_4", "assassin_5", "assassin_6", "assassin_7", "assassin_8", "assassin_9", "assassin_10"]},
	"bard": {"name": "Bard", "model": "Rogue", "weapon": "Rapier", "hp": 120.0, "speed": 270.0, "desc": "Battle musician. Sound waves, stuns and long buffs.", "skills": ["bard_1", "bard_2", "bard_3", "bard_4", "bard_5", "bard_6", "bard_7", "bard_8", "bard_9", "bard_10"]},
	"priest": {"name": "Priest", "model": "Mage", "weapon": "Wand", "hp": 115.0, "speed": 260.0, "desc": "Holy caster. Strongest healing, with light-based attacks.", "skills": ["priest_1", "priest_2", "priest_3", "priest_4", "priest_5", "priest_6", "priest_7", "priest_8", "priest_9", "priest_10"]},
	"gladiator": {"name": "Gladiator", "model": "Barbarian", "weapon": "Axe", "hp": 150.0, "speed": 255.0, "desc": "Arena fighter. Wide swings, leaps and knockbacks.", "skills": ["gladiator_1", "gladiator_2", "gladiator_3", "gladiator_4", "gladiator_5", "gladiator_6", "gladiator_7", "gladiator_8", "gladiator_9", "gladiator_10"]},
	"spirit_master": {"name": "Spirit Master", "model": "Mage", "weapon": "Wand", "hp": 115.0, "speed": 265.0, "desc": "Commands spirits. Drains life and controls the fight from range.", "skills": ["spirit_master_1", "spirit_master_2", "spirit_master_3", "spirit_master_4", "spirit_master_5", "spirit_master_6", "spirit_master_7", "spirit_master_8", "spirit_master_9", "spirit_master_10"]},
}

# Hotbar keys in order, and the level each slot unlocks at.
const SLOT_KEYS: Array = ["LMB", "RMB", "Q", "E", "R", "T", "1", "2", "3", "4"]
const SLOT_UNLOCK: Array = [1, 1, 2, 3, 4, 5, 6, 7, 8, 9]
const MAX_LEVEL: int = 10
const HP_PER_LEVEL: float = 12.0

const ENEMIES: Dictionary = {
	"slime": {"name": "Glade Slime", "hp": 30.0, "speed": 120.0, "radius": 16.0, "xp": 6},
	"wolf": {"name": "Restless Bones", "hp": 45.0, "speed": 185.0, "radius": 15.0, "xp": 10},
	"wisp": {"name": "Lantern Bat", "hp": 32.0, "speed": 135.0, "radius": 12.0, "xp": 12},
	"brute": {"name": "Bone Warden", "hp": 150.0, "speed": 85.0, "radius": 26.0, "xp": 30},
	"boss": {"name": "The Hollow Wyrm", "hp": 1400.0, "speed": 70.0, "radius": 44.0, "xp": 250},
	"mage": {"name": "Bone Caller", "hp": 55.0, "speed": 95.0, "radius": 15.0, "xp": 18},
	"stalker": {"name": "Grave Stalker", "hp": 50.0, "speed": 200.0, "radius": 14.0, "xp": 16},
	"dummy": {"name": "Training Dummy", "hp": 1000000.0, "speed": 0.0, "radius": 22.0, "xp": 0, "passive": true},
	"cow": {"name": "Greenfold Cow", "hp": 40.0, "speed": 45.0, "radius": 24.0, "xp": 3, "passive": true},
	"frog": {"name": "Mire Frog", "ai": "slime", "hp": 26.0, "speed": 130.0, "radius": 14.0, "xp": 6},
	"rat": {"name": "Dock Rat", "ai": "wolf", "hp": 20.0, "speed": 200.0, "radius": 11.0, "xp": 5},
	"crab": {"name": "Tide Crab", "ai": "wolf", "hp": 34.0, "speed": 110.0, "radius": 15.0, "xp": 7},
	"snake": {"name": "Reed Viper", "ai": "stalker", "hp": 30.0, "speed": 190.0, "radius": 12.0, "xp": 11},
	"spider": {"name": "Web Lurker", "ai": "stalker", "hp": 48.0, "speed": 205.0, "radius": 15.0, "xp": 15},
	"wasp": {"name": "Amber Wasp", "ai": "wisp", "hp": 28.0, "speed": 150.0, "radius": 12.0, "xp": 11},
	"greywolf": {"name": "Grey Wolf", "ai": "wolf", "hp": 55.0, "speed": 200.0, "radius": 16.0, "xp": 13},
	"mushnub": {"name": "Sporeling", "ai": "slime", "hp": 40.0, "speed": 115.0, "radius": 16.0, "xp": 9},
	"bear": {"name": "Hollow Bear", "ai": "brute", "hp": 190.0, "speed": 95.0, "radius": 27.0, "xp": 34},
	"treant": {"name": "Mosswalker", "ai": "brute", "hp": 220.0, "speed": 70.0, "radius": 28.0, "xp": 38},
	"cyclops": {"name": "One-Eye", "ai": "brute", "hp": 240.0, "speed": 85.0, "radius": 28.0, "xp": 42},
	"orc": {"name": "Tusk Raider", "ai": "wolf", "hp": 80.0, "speed": 170.0, "radius": 17.0, "xp": 20},
	"orc_chief": {"name": "Skull Chieftain", "ai": "brute", "hp": 260.0, "speed": 90.0, "radius": 28.0, "xp": 45},
	"yeti": {"name": "Frost Yeti", "ai": "brute", "hp": 250.0, "speed": 90.0, "radius": 28.0, "xp": 44},
	"cactoro": {"name": "Thornback", "ai": "mage", "hp": 60.0, "speed": 95.0, "radius": 16.0, "xp": 19},
	"ghost": {"name": "Lost Lantern", "ai": "mage", "hp": 50.0, "speed": 100.0, "radius": 15.0, "xp": 18},
	"skullghost": {"name": "Grave Wisp", "ai": "wisp", "hp": 44.0, "speed": 140.0, "radius": 13.0, "xp": 16},
	"mushroom_king": {"name": "The Mushroom King", "ai": "boss", "hp": 1100.0, "speed": 65.0, "radius": 40.0, "xp": 200},
	"elder_wyrm": {"name": "Emberwing", "ai": "boss", "hp": 1700.0, "speed": 70.0, "radius": 44.0, "xp": 320},
	"deer": {"name": "Glade Deer", "hp": 35.0, "speed": 70.0, "radius": 18.0, "xp": 3, "passive": true},
	"bunny": {"name": "Burrow Hare", "hp": 18.0, "speed": 85.0, "radius": 12.0, "xp": 2, "passive": true},
	"chicken": {"name": "Hedge Hen", "hp": 12.0, "speed": 60.0, "radius": 10.0, "xp": 1, "passive": true},
	"pig": {"name": "Root Hog", "hp": 38.0, "speed": 55.0, "radius": 18.0, "xp": 3, "passive": true},
	"sheep": {"name": "Woolcombe Sheep", "hp": 36.0, "speed": 50.0, "radius": 18.0, "xp": 3, "passive": true},
	"horse": {"name": "Wild Horse", "hp": 60.0, "speed": 95.0, "radius": 24.0, "xp": 4, "passive": true},
}

# ---- World layout (simulation units, 32 per metre) ----
# One region for now: a starter town with roads out to enemy camps and a boss lair.
# More regions slot in later by adding towns, camps and roads here.
const WORLD_HALF: float = 29600.0
const TOWN: Dictionary = {"name": "Lanternhollow", "pos": Vector2(0.0, 0.0), "radius": 880.0}
# Town buildings. "model" is a file in assets/buildings, "radius" is how much
# ground it blocks.
const BUILDINGS: Array = [
	{"pos": Vector2(-672.0, -96.0), "model": "blacksmith", "scale": 6.0, "radius": 135.0},
	{"pos": Vector2(-240.0, -688.0), "model": "barracks", "scale": 6.0, "radius": 135.0},
	{"pos": Vector2(-360.0, -210.0), "model": "tower_A", "scale": 5.5, "radius": 110.0},
	{"pos": Vector2(385.0, 235.0), "model": "tavern", "scale": 6.0, "radius": 130.0},
	{"pos": Vector2(-480.0, 576.0), "model": "home_A", "scale": 7.0, "radius": 110.0},
	{"pos": Vector2(-160.0, 688.0), "model": "home_B", "scale": 6.5, "radius": 115.0},
	{"pos": Vector2(192.0, 704.0), "model": "home_A", "scale": 7.0, "radius": 110.0},
	{"pos": Vector2(-740.0, 270.0), "model": "windmill", "scale": 6.0, "radius": 95.0},
	{"pos": Vector2(-2510.0, -120.0), "model": "lumbermill", "scale": 6.0, "radius": 120.0},
	{"pos": Vector2(-468.6, 3241.3), "model": "mine", "scale": 6.5, "radius": 125.0},
	{"pos": Vector2(-620.0, -480.0), "model": "church", "scale": 6.0, "radius": 112.0},
	{"pos": Vector2(340.0, -720.0), "model": "archeryrange", "scale": 6.0, "radius": 92.0},
	{"pos": Vector2(4182.6, -205.1), "model": "tower_B", "scale": 5.5, "radius": 85.0},
	{"pos": Vector2(-1178.2, -1222.9), "model": "tower_B", "scale": 5.5, "radius": 85.0},
	{"pos": Vector2(780.0, 100.0), "model": "watermill", "scale": 4.2, "radius": 78.0},
]
# People in town. role "quest" hands out quests, role "shop" opens the shop
# with the same id in SHOPS. Rowan must stay first: quests point at him.
const NPCS: Array = [
	{"id": "rowan", "name": "Rowan", "title": "Quest Giver", "role": "quest", "pos": Vector2(144.0, 48.0)},
	{"id": "weapons", "name": "Brann", "title": "Weaponsmith", "role": "shop", "pos": Vector2(-371.2, -52.8)},
	{"id": "armour", "name": "Ysolde", "title": "Armourer", "role": "shop", "pos": Vector2(-139.2, -401.6)},
	{"id": "magic", "name": "Maren", "title": "Emberlight Sage", "role": "shop", "pos": Vector2(313.6, -313.6)},
	{"id": "auction", "name": "Odalys", "title": "Auctioneer", "role": "auction", "pos": Vector2(240.0, 344.0)},
	{"id": "hub_wayfarers_rest_shop", "name": "Hesta", "title": "Cobbler", "role": "shop", "shop": "boots", "model": "weapons", "hub": "wayfarers_rest", "pos": Vector2(5125.5, -586.6)},
	{"id": "hub_wayfarers_rest_work", "name": "Old Garrick", "title": "Innkeeper", "role": "bounty", "model": "auction", "hub": "wayfarers_rest", "pos": Vector2(5351.1, -631.7), "bounty": {"title": "Wolves at the Door", "text": "Thin the Grey Wolves prowling near the inn", "kind": "greywolf", "count": 6, "gold": 60, "xp": 80, "rarity": 1}},
	{"id": "hub_tidewatch_shop", "name": "Sela", "title": "Beachcomber", "role": "shop", "shop": "necklaces", "model": "rowan", "hub": "tidewatch", "pos": Vector2(-5940.5, -24093.6)},
	{"id": "hub_tidewatch_work", "name": "Bram", "title": "Castaway", "role": "bounty", "model": "weapons", "hub": "tidewatch", "pos": Vector2(-5884.9, -23870.5), "bounty": {"title": "Claws in the Shallows", "text": "Clear Tide Crabs off the beach", "kind": "crab", "count": 6, "gold": 30, "xp": 40, "rarity": 1}},
	{"id": "hub_halfway_house_shop", "name": "Mott", "title": "Saddler", "role": "shop", "shop": "belts", "model": "weapons", "hub": "halfway_house", "pos": Vector2(-2327.3, -13160.0)},
	{"id": "hub_halfway_house_work", "name": "Wenna", "title": "Innkeeper", "role": "bounty", "model": "auction", "hub": "halfway_house", "pos": Vector2(-2382.9, -13383.1), "bounty": {"title": "Rats in the Cellar", "text": "Kill the Dock Rats raiding the stores", "kind": "rat", "count": 6, "gold": 40, "xp": 50, "rarity": 1}},
	{"id": "hub_hunters_lodge_shop", "name": "Dain", "title": "Trapper", "role": "shop", "shop": "gloves", "model": "rowan", "hub": "hunters_lodge", "pos": Vector2(-6127.0, -3848.0)},
	{"id": "hub_hunters_lodge_work", "name": "Oryn", "title": "Huntmaster", "role": "bounty", "model": "armour", "hub": "hunters_lodge", "pos": Vector2(-5939.9, -3714.3), "bounty": {"title": "Viper Skins", "text": "Bring down Reed Vipers for the lodge", "kind": "snake", "count": 5, "gold": 60, "xp": 80, "rarity": 1}},
	{"id": "hub_ember_shrine_shop", "name": "Sister Alba", "title": "Keeper of Charms", "role": "shop", "shop": "trinkets", "model": "magic", "hub": "ember_shrine", "pos": Vector2(1965.6, -8296.4)},
	{"id": "hub_ember_shrine_work", "name": "Brother Tam", "title": "Shrine Keeper", "role": "bounty", "model": "auction", "hub": "ember_shrine", "pos": Vector2(2007.2, -8522.6), "bounty": {"title": "Snuff the Lanterns", "text": "Put out the Lantern Bats troubling pilgrims", "kind": "wisp", "count": 6, "gold": 80, "xp": 100, "rarity": 2}},
	{"id": "hub_sunken_well_shop", "name": "Jorren", "title": "Travelling Jeweller", "role": "shop", "shop": "rings", "model": "auction", "hub": "sunken_well", "pos": Vector2(7570.5, 7389.5)},
	{"id": "hub_sunken_well_work", "name": "Ilse", "title": "Caravan Master", "role": "bounty", "model": "armour", "hub": "sunken_well", "pos": Vector2(7412.5, 7222.3), "bounty": {"title": "Stingers", "text": "Clear Amber Wasps off the caravan road", "kind": "wasp", "count": 6, "gold": 70, "xp": 90, "rarity": 2}},
	{"id": "hub_ranger_post_shop", "name": "Bryn", "title": "Quartermaster", "role": "shop", "shop": "helms", "model": "armour", "hub": "ranger_post", "pos": Vector2(-15287.6, -11384.8)},
	{"id": "hub_ranger_post_work", "name": "Ffion", "title": "Ranger Captain", "role": "bounty", "model": "rowan", "hub": "ranger_post", "pos": Vector2(-15475.7, -11517.1), "bounty": {"title": "Bear Trouble", "text": "Drive off the Hollow Bears", "kind": "bear", "count": 3, "gold": 120, "xp": 150, "rarity": 2}},
	{"id": "hub_frostgate_hut_work", "name": "Halvard", "title": "Trapper", "role": "bounty", "model": "weapons", "hub": "frostgate_hut", "pos": Vector2(5195.3, -20325.9), "bounty": {"title": "The Pass Must Hold", "text": "Bring down Frost Yetis near the pass", "kind": "yeti", "count": 2, "gold": 140, "xp": 170, "rarity": 3}},
	{"id": "hub_amber_mill_work", "name": "Odo", "title": "Miller", "role": "bounty", "model": "weapons", "hub": "amber_mill", "pos": Vector2(16768.3, -4320.9), "bounty": {"title": "Raiders at the Mill", "text": "Fight off the Tusk Raiders", "kind": "orc", "count": 6, "gold": 110, "xp": 140, "rarity": 2}},
	{"id": "hub_pilgrims_stair_work", "name": "Sefa", "title": "Pilgrim", "role": "bounty", "model": "magic", "hub": "pilgrims_stair", "pos": Vector2(19272.1, 19094.5), "bounty": {"title": "Thorns on the Stair", "text": "Cut back the Thornbacks along the stair", "kind": "cactoro", "count": 6, "gold": 110, "xp": 140, "rarity": 2}},
]
const NPC: Dictionary = {"name": "Rowan", "pos": Vector2(144.0, 48.0)}

const CAMPS: Array = [
	{"id": "slime_meadow", "name": "Slime Meadow", "pos": Vector2(3753.6, 4222.8), "radius": 340.0, "spawns": {"slime": 5}},
	{"id": "east_road", "name": "East Road", "pos": Vector2(9370.9, -1874.2), "radius": 340.0, "spawns": {"wolf": 3}},
	{"id": "west_wood", "name": "West Wood", "pos": Vector2(-9639.1, -6885.1), "radius": 340.0, "spawns": {"wolf": 3, "slime": 2, "stalker": 1}},
	{"id": "wisp_glade", "name": "Bat Glade", "pos": Vector2(2605.8, -14145.6), "radius": 360.0, "spawns": {"wisp": 3, "wolf": 1}},
	{"id": "thorn_hollow", "name": "Warden Hollow", "pos": Vector2(-15012.7, 7901.4), "radius": 360.0, "spawns": {"brute": 1, "wolf": 2, "mage": 1}},
	{"id": "south_ruin", "name": "South Ruin", "pos": Vector2(14357.7, 15202.3), "radius": 380.0, "spawns": {"brute": 2, "wisp": 2, "mage": 1, "stalker": 1}},
	{"id": "stag_lair", "name": "Wyrm's Hollow", "pos": Vector2(21910.9, -21444.7), "radius": 560.0, "spawns": {"boss": 1}},
	{"id": "pasture", "name": "Greenfold Pasture", "pos": Vector2(4076.5, -3442.4), "radius": 300.0, "spawns": {"cow": 6}, "peaceful": true},
	{"id": "tide_pools", "name": "Tide Pools", "pos": Vector2(-5960.0, -27874.5), "radius": 220.0, "spawns": {"crab": 5}},
	{"id": "wreck_cove", "name": "Wreck Cove", "pos": Vector2(-4514.2, -22570.9), "radius": 280.0, "spawns": {"rat": 4, "snake": 1}},
	{"id": "frog_marsh", "name": "Reedmere", "pos": Vector2(2731.8, -6829.4), "radius": 320.0, "spawns": {"frog": 5, "snake": 2}},
	{"id": "deer_glade", "name": "Fawn Glade", "pos": Vector2(-1874.2, -9370.9), "radius": 320.0, "spawns": {"deer": 5, "bunny": 4}, "peaceful": true},
	{"id": "wasp_hollow", "name": "Amber Hollow", "pos": Vector2(5381.3, 1637.8), "radius": 320.0, "spawns": {"wasp": 4, "mushnub": 2}},
	{"id": "spore_ring", "name": "Sporewood", "pos": Vector2(9021.2, 9742.9), "radius": 340.0, "spawns": {"mushnub": 5, "frog": 1}},
	{"id": "mushroom_court", "name": "The Mushroom Court", "pos": Vector2(19181.3, 5837.8), "radius": 520.0, "spawns": {"mushroom_king": 1, "mushnub": 4}},
	{"id": "wolf_ridge", "name": "Howling Ridge", "pos": Vector2(-14107.7, -2227.5), "radius": 340.0, "spawns": {"greywolf": 4}},
	{"id": "bear_den", "name": "Bear Hollow", "pos": Vector2(-21619.0, -15313.4), "radius": 360.0, "spawns": {"bear": 2, "greywolf": 2}},
	{"id": "spider_thicket", "name": "Webwood", "pos": Vector2(-7118.6, 10678.0), "radius": 340.0, "spawns": {"spider": 4, "snake": 1}},
	{"id": "orc_camp", "name": "Tusk Camp", "pos": Vector2(-23653.8, 2628.2), "radius": 380.0, "spawns": {"orc": 4, "orc_chief": 1}},
	{"id": "treant_grove", "name": "Mosswalker Grove", "pos": Vector2(-13192.8, 20229.0), "radius": 360.0, "spawns": {"treant": 2, "mushnub": 2}},
	{"id": "yeti_pass", "name": "Frostfang Pass", "pos": Vector2(8107.1, -25222.1), "radius": 360.0, "spawns": {"yeti": 2, "greywolf": 2}},
	{"id": "cyclops_crag", "name": "One-Eye Crag", "pos": Vector2(25222.1, -8107.1), "radius": 380.0, "spawns": {"cyclops": 2, "orc": 2}},
	{"id": "lantern_graves", "name": "Lantern Graves", "pos": Vector2(2551.5, 21262.7), "radius": 360.0, "spawns": {"ghost": 2, "skullghost": 3}},
	{"id": "thorn_flats", "name": "Thorn Flats", "pos": Vector2(23777.5, 23777.5), "radius": 360.0, "spawns": {"cactoro": 4, "snake": 2}},
	{"id": "ember_roost", "name": "Emberwing Roost", "pos": Vector2(-28359.3, -26403.5), "radius": 560.0, "spawns": {"elder_wyrm": 1}},
	{"id": "wildmane", "name": "Wildmane Meadow", "pos": Vector2(4271.2, 12101.7), "radius": 320.0, "spawns": {"horse": 4}, "peaceful": true},
	{"id": "woolcombe", "name": "Woolcombe", "pos": Vector2(-3975.1, -1788.8), "radius": 280.0, "spawns": {"sheep": 5, "chicken": 3}, "peaceful": true},
	{"id": "hare_run", "name": "Hare Run", "pos": Vector2(9377.5, -9377.5), "radius": 320.0, "spawns": {"bunny": 5, "deer": 2, "pig": 2}, "peaceful": true},
]
# Roads as pairs of points. "town" is the town centre, other names are camp ids.
const ROADS: Array = [
	["town", "slime_meadow"], ["town", "east_road"], ["town", "west_wood"], ["town", "wisp_glade"],
	["town", "thorn_hollow"], ["slime_meadow", "south_ruin"], ["east_road", "stag_lair"],
	["town", "pasture"], ["town", "grove"], ["town", "quarry"],
	["north_fork", "shore"],
	["slime_meadow", "spore_ring"], ["spore_ring", "mushroom_court"], ["east_road", "cyclops_crag"], ["west_wood", "bear_den"], ["bear_den", "ember_roost"],
	["thorn_hollow", "orc_camp"], ["wisp_glade", "yeti_pass"], ["south_ruin", "thorn_flats"], ["town", "frog_marsh"], ["west_wood", "wolf_ridge"], ["thorn_hollow", "spider_thicket"],
	["slime_meadow", "wildmane"], ["wildmane", "lantern_graves"], ["pasture", "hare_run"], ["spider_thicket", "treant_grove"],
]
const ROAD_HALF_WIDTH: float = 60.0

# Quests are handed out in order by the town NPC.
const QUESTS: Array = [
	{"title": "Sticky Situation", "text": "Clear 4 Glade Slimes from the Slime Meadow", "kind": "slime", "count": 4, "camp": "slime_meadow", "gold": 30, "xp": 40, "rarity": 1},
	{"title": "Restless Bones", "text": "Destroy 5 Restless Bones on the East Road", "kind": "wolf", "count": 5, "camp": "east_road", "gold": 50, "xp": 60, "rarity": 1},
	{"title": "Lights in the Trees", "text": "Kill 3 Lantern Bats in the Bat Glade", "kind": "wisp", "count": 3, "camp": "wisp_glade", "gold": 70, "xp": 90, "rarity": 2},
	{"title": "Warden Trouble", "text": "Bring down 2 Bone Wardens", "kind": "brute", "count": 2, "camp": "thorn_hollow", "gold": 100, "xp": 120, "rarity": 2},
	{"title": "The Hollow Wyrm", "text": "Slay the Hollow Wyrm in its lair", "kind": "boss", "count": 1, "camp": "stag_lair", "gold": 300, "xp": 300, "rarity": 3},
]

# ---- Items ----
# Gear slots and the stat each one carries. Dropped items roll a slot, then a
# value from the table for their rarity.
# The kinds of gear that exist, and the places you can wear them. There are two
# ring fingers, so a Ring can go in either "Ring" or "Ring 2".
const GEAR_SLOTS: Array = ["Weapon", "Focus", "Helm", "Armour", "Gloves", "Belt", "Boots", "Ring", "Necklace", "Trinket"]
const EQUIP_SLOTS: Array = ["Helm", "Armour", "Gloves", "Belt", "Boots", "Weapon", "Necklace", "Ring", "Ring 2", "Trinket", "Focus"]
const SLOT_LABEL: Dictionary = {
	"Weapon": "Main Hand", "Focus": "Off Hand", "Helm": "Helm", "Armour": "Suit", "Gloves": "Gloves",
	"Belt": "Belt", "Boots": "Boots", "Ring": "Ring", "Ring 2": "Ring", "Necklace": "Necklace", "Trinket": "Trinket",
}
const RARITY_NAMES: Array = ["Common", "Uncommon", "Rare", "Epic"]
const RARITY_PREFIX: Array = ["Worn", "Fine", "Runed", "Heartwood"]
const ITEM_NAMES: Dictionary = {
	"Weapon": ["Staff", "Blade", "Bow", "Maul", "Daggers", "Lute"],
	"Armour": ["Robe", "Jerkin", "Mail", "Plate"],
	"Focus": ["Charm", "Sigil", "Lantern", "Tome"],
	"Helm": ["Helm", "Hood", "Coif", "Cap"],
	"Gloves": ["Gloves", "Gauntlets", "Bracers"],
	"Belt": ["Belt", "Sash", "Girdle"],
	"Boots": ["Boots", "Greaves", "Treads"],
	"Ring": ["Ring", "Band", "Signet"],
	"Necklace": ["Amulet", "Pendant", "Torc"],
	"Trinket": ["Talisman", "Relic", "Idol"],
}
const ITEM_STATS: Dictionary = {
	"Weapon": {"stat": "damage", "values": [0.05, 0.12, 0.22, 0.38]},
	"Armour": {"stat": "hp", "values": [15.0, 35.0, 70.0, 130.0]},
	"Focus": {"stat": "haste", "values": [0.04, 0.08, 0.14, 0.22]},
	"Helm": {"stat": "armor", "values": [10.0, 22.0, 40.0, 70.0]},
	"Gloves": {"stat": "armor", "values": [6.0, 14.0, 26.0, 45.0]},
	"Belt": {"stat": "hp", "values": [8.0, 18.0, 36.0, 65.0]},
	"Boots": {"stat": "armor", "values": [6.0, 14.0, 26.0, 45.0]},
	"Ring": {"stat": "damage", "values": [0.02, 0.04, 0.07, 0.11]},
	"Necklace": {"stat": "haste", "values": [0.02, 0.04, 0.07, 0.11]},
	"Trinket": {"stat": "damage", "values": [0.03, 0.06, 0.11, 0.18]},
}
# Armour rating carried by a piece on top of its main stat.
const ITEM_ARMOR: Dictionary = {"Armour": [20.0, 45.0, 80.0, 140.0], "Belt": [4.0, 8.0, 14.0, 24.0]}
# How armour rating turns into protection: rating / (rating + this).
const ARMOR_HALF: float = 260.0
# Better gear carries a second stat as well. Common gear has none.
const ITEM_BONUS: Dictionary = {
	"Weapon": {"stat": "haste", "values": [0.0, 0.0, 0.04, 0.08]},
	"Armour": {"stat": "guard", "values": [0.0, 0.0, 0.03, 0.06]},
	"Focus": {"stat": "damage", "values": [0.0, 0.0, 0.05, 0.10]},
	"Trinket": {"stat": "hp", "values": [0.0, 0.0, 15.0, 30.0]},
	"Helm": {"stat": "hp", "values": [0.0, 0.0, 10.0, 22.0]},
	"Necklace": {"stat": "damage", "values": [0.0, 0.0, 0.03, 0.06]},
}
# What each tier of armour is made of, shown in the bags window.
const ARMOUR_TIER: Array = ["Cloth and hide", "Hardened leather", "Runed steel", "Heartwood gilt plate"]
const SALVAGE_GOLD: Array = [4, 10, 25, 60]
const INVENTORY_SIZE: int = 30
# Chance an enemy drops an item, by kind.
const ITEM_CHANCE: Dictionary = {"slime": 0.2, "wolf": 0.25, "wisp": 0.3, "brute": 0.65, "boss": 1.0, "cow": 0.0, "mage": 0.35, "stalker": 0.3}

# What each shop sells. Bought gear goes into your bags and is equipped if it
# beats what you are wearing.
const SHOPS: Dictionary = {
	"weapons": {"slot": "Weapon", "stat": "damage", "stock": [
		{"name": "Ashwood Arms", "cost": 30, "value": 0.12, "rarity": 1},
		{"name": "Emberwood Arms", "cost": 110, "value": 0.24, "rarity": 2},
		{"name": "Hollowheart Arms", "cost": 320, "value": 0.42, "rarity": 3},
	]},
	"armour": {"slot": "Armour", "stat": "hp", "stock": [
		{"name": "Hardened Leathers", "cost": 30, "value": 36.0, "rarity": 1},
		{"name": "Warden's Mail", "cost": 110, "value": 74.0, "rarity": 2},
		{"name": "Wyrmbone Plate", "cost": 320, "value": 140.0, "rarity": 3},
	]},
	"magic": {"slot": "Focus", "stat": "haste", "stock": [
		{"name": "Ember Charm", "cost": 40, "value": 0.10, "rarity": 1},
		{"name": "Lantern Focus", "cost": 110, "value": 0.20, "rarity": 2},
		{"name": "Heartwood Sigil", "cost": 260, "value": 0.35, "rarity": 3},
	]},
	"boots": {"slot": "Boots", "stat": "armor", "stock": [
		{"name": "Trail Boots", "cost": 35, "value": 15.0, "rarity": 1},
		{"name": "Ironshod Greaves", "cost": 120, "value": 27.0, "rarity": 2},
		{"name": "Stormstride Treads", "cost": 340, "value": 47.0, "rarity": 3},
	]},
	"necklaces": {"slot": "Necklace", "stat": "haste", "stock": [
		{"name": "Shell Pendant", "cost": 45, "value": 0.045, "rarity": 1},
		{"name": "Lantern Locket", "cost": 140, "value": 0.075, "rarity": 2},
		{"name": "Heartwood Torc", "cost": 380, "value": 0.115, "rarity": 3},
	]},
	"belts": {"slot": "Belt", "stat": "hp", "stock": [
		{"name": "Stitched Belt", "cost": 35, "value": 19.0, "rarity": 1},
		{"name": "Warden's Girdle", "cost": 120, "value": 38.0, "rarity": 2},
		{"name": "Heartwood Cinch", "cost": 340, "value": 68.0, "rarity": 3},
	]},
	"gloves": {"slot": "Gloves", "stat": "armor", "stock": [
		{"name": "Trapper's Mitts", "cost": 35, "value": 15.0, "rarity": 1},
		{"name": "Runed Gauntlets", "cost": 120, "value": 27.0, "rarity": 2},
		{"name": "Emberforged Grips", "cost": 340, "value": 47.0, "rarity": 3},
	]},
	"trinkets": {"slot": "Trinket", "stat": "damage", "stock": [
		{"name": "Lucky Knucklebone", "cost": 45, "value": 0.065, "rarity": 1},
		{"name": "Stormglass Charm", "cost": 140, "value": 0.115, "rarity": 2},
		{"name": "Dragon's Eye", "cost": 380, "value": 0.19, "rarity": 3},
	]},
	"rings": {"slot": "Ring", "stat": "damage", "stock": [
		{"name": "Copper Band", "cost": 45, "value": 0.045, "rarity": 1},
		{"name": "Emberstone Ring", "cost": 140, "value": 0.075, "rarity": 2},
		{"name": "Wyrmfire Signet", "cost": 380, "value": 0.115, "rarity": 3},
	]},
	"helms": {"slot": "Helm", "stat": "armor", "stock": [
		{"name": "Ridgeback Cap", "cost": 35, "value": 23.0, "rarity": 1},
		{"name": "Warden's Helm", "cost": 120, "value": 42.0, "rarity": 2},
		{"name": "Wyrmcrest Helm", "cost": 340, "value": 74.0, "rarity": 3},
	]},
}


# How a stat reads in menus, e.g. "+25% damage".
static func stat_text(stat: String, value: float) -> String:
	if stat == "damage":
		return "+" + str(int(round(value * 100.0))) + "% damage"
	if stat == "hp":
		return "+" + str(int(round(value))) + " health"
	if stat == "haste":
		return str(int(round(value * 100.0))) + "% faster cooldowns"
	if stat == "guard":
		return str(int(round(value * 100.0))) + "% less damage taken"
	if stat == "armor":
		return "+" + str(int(round(value))) + " armour"
	return ""


# Everything an item does, e.g. "+70 health,  8% less damage taken".
static func item_text(item: Dictionary) -> String:
	var text: String = stat_text(item["stat"], item["value"])
	var plating: float = item.get("armor", 0.0)
	if plating > 0.0:
		text += ",  " + stat_text("armor", plating)
	var bonus: float = item.get("bonus", 0.0)
	if bonus > 0.0:
		text += ",  " + stat_text(item.get("bonus_stat", ""), bonus)
	return text


# The second stat an item of this slot and rarity carries, added to the item.
static func add_bonus(item: Dictionary) -> Dictionary:
	var plating: Array = ITEM_ARMOR.get(item["slot"], [])
	if not plating.is_empty():
		item["armor"] = plating[item["rarity"]]
	var table: Dictionary = ITEM_BONUS.get(item["slot"], {})
	if table.is_empty():
		return item
	var amount: float = table["values"][item["rarity"]]
	if amount > 0.0:
		item["bonus_stat"] = table["stat"]
		item["bonus"] = amount
	return item


# A one-line summary of a skill for the skill menu.
static func skill_summary(id: String) -> String:
	var def: Dictionary = DEFS[id]
	var parts: PackedStringArray = PackedStringArray()
	var damage: float = def.get("damage", 0.0)
	if damage > 0.0:
		parts.append(str(int(damage)) + " damage")
	var cooldown: float = def.get("cooldown", 0.0)
	parts.append(str(snappedf(cooldown, 0.1)) + "s cooldown")
	return "  ".join(parts)


# Friendly stops beside the roads. "road" is the spot on the road they sit by.
const HUBS: Array = [
	{"id": "wayfarers_rest", "name": "Wayfarer's Rest", "kind": "inn", "pos": Vector2(5232.4, -638.6), "radius": 320.0, "stone": true, "road": Vector2(5154.0, -1030.8)},
	{"id": "tidewatch", "name": "Tidewatch Camp", "kind": "camp", "pos": Vector2(-5883.6, -23989.3), "radius": 320.0, "stone": false, "road": Vector2(-5495.5, -24086.1)},
	{"id": "halfway_house", "name": "The Halfway House", "kind": "inn", "pos": Vector2(-2384.2, -13264.3), "radius": 320.0, "stone": true, "road": Vector2(-2772.4, -13167.5)},
	{"id": "hunters_lodge", "name": "Hunters' Lodge", "kind": "camp", "pos": Vector2(-6016.0, -3805.6), "radius": 320.0, "stone": false, "road": Vector2(-5783.5, -4131.1)},
	{"id": "ember_shrine", "name": "Shrine of the Ember", "kind": "shrine", "pos": Vector2(1956.9, -8414.9), "radius": 320.0, "stone": false, "road": Vector2(1563.5, -8487.4)},
	{"id": "sunken_well", "name": "Sunken Well Market", "kind": "market", "pos": Vector2(7469.7, 7326.5), "radius": 320.0, "stone": true, "road": Vector2(7178.9, 7601.1)},
	{"id": "ranger_post", "name": "Ranger Post", "kind": "post", "pos": Vector2(-15398.9, -11426.4), "radius": 320.0, "stone": true, "road": Vector2(-15629.0, -11099.2)},
	{"id": "frostgate_hut", "name": "Frostgate Hut", "kind": "hut", "pos": Vector2(5273.3, -20415.6), "radius": 320.0, "stone": false, "road": Vector2(5631.5, -20237.7)},
	{"id": "amber_mill", "name": "Amber Mill", "kind": "farm", "pos": Vector2(16650.3, -4306.7), "radius": 320.0, "stone": false, "road": Vector2(16503.9, -4679.0)},
	{"id": "pilgrims_stair", "name": "Pilgrim's Stair", "kind": "shrine", "pos": Vector2(19336.9, 19194.1), "radius": 320.0, "stone": false, "road": Vector2(19067.6, 19489.9)},
]
