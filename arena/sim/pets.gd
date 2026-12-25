extends RefCounted
# Pets: rare companions. Combat pets are miniature versions of the monsters
# you kill; skilling pets turn up while you work a trade. Each has the same
# small chance every time, you can only find each one once, and whichever you
# have out follows you and fetches the loot off the ground.

const CHANCE: float = 0.01
const COMBAT: Array = ["pet_slime", "pet_wolf", "pet_wisp", "pet_stalker", "pet_mage", "pet_brute", "pet_boss"]
const SKILLING: Array = ["pet_woodcutting", "pet_mining", "pet_skinning", "pet_smithing", "pet_leatherworking", "pet_carving"]

# from: the enemy kind or trade that can drop it. The rest tells the view what
# to draw: model file, size, whether the model needs standing up (zup), how
# high it floats, an optional tint, and its idle and walk animations.
const PETS: Dictionary = {
	"pet_slime": {"name": "Gloop", "from": "slime", "source": "Glade Slimes", "path": "res://assets/monsters/Slime.fbx", "scale": 0.2, "zup": true, "idle": "Armature|Slime_Idle", "walk": "Armature|Slime_Walk"},
	"pet_wolf": {"name": "Rattle", "from": "wolf", "source": "Restless Bones", "path": "res://assets/kaykit/Skeleton_Minion.glb", "scale": 0.45},
	"pet_wisp": {"name": "Flit", "from": "wisp", "source": "Lantern Bats", "path": "res://assets/monsters/Bat.fbx", "scale": 0.2, "zup": true, "hover": 1.1, "idle": "BatArmature|Bat_Flying", "walk": "BatArmature|Bat_Flying"},
	"pet_stalker": {"name": "Shade", "from": "stalker", "source": "Grave Stalkers", "path": "res://assets/kaykit/Skeleton_Rogue.glb", "scale": 0.45},
	"pet_mage": {"name": "Hexling", "from": "mage", "source": "Bone Callers", "path": "res://assets/kaykit/Skeleton_Mage.glb", "scale": 0.45},
	"pet_brute": {"name": "Little Warden", "from": "brute", "source": "Bone Wardens", "path": "res://assets/kaykit/Skeleton_Warrior.glb", "scale": 0.55},
	"pet_boss": {"name": "Wyrmling", "from": "boss", "source": "The Hollow Wyrm", "path": "res://assets/monsters/Dragon.fbx", "scale": 0.3, "zup": true, "hover": 1.2, "idle": "DragonArmature|Dragon_Flying", "walk": "DragonArmature|Dragon_Flying"},
	"pet_woodcutting": {"name": "Bramble", "from": "woodcutting", "source": "Chopping trees", "path": "res://assets/monsters/Pig.fbx", "scale": 0.075, "zup": true, "idle": "Armature|Idle", "walk": "Armature|Idle"},
	"pet_mining": {"name": "Ember", "from": "mining", "source": "Mining ore", "path": "res://assets/monsters/Bat.fbx", "scale": 0.17, "zup": true, "hover": 1.0, "tint": Color(1.0, 0.5, 0.1), "idle": "BatArmature|Bat_Flying", "walk": "BatArmature|Bat_Flying"},
	"pet_skinning": {"name": "Clover", "from": "skinning", "source": "Taking hides", "path": "res://assets/monsters/Cow.fbx", "scale": 0.11, "zup": true, "idle": "Armature|Idle", "walk": "Armature|Walk"},
	"pet_smithing": {"name": "Clang", "from": "smithing", "source": "Working the forge", "path": "res://assets/kaykit/Barbarian.glb", "scale": 0.42, "bare": true},
	"pet_leatherworking": {"name": "Tuft", "from": "leatherworking", "source": "Working the tanning rack", "path": "res://assets/monsters/Sheep.fbx", "scale": 0.11, "zup": true, "idle": "Armature|Idle", "walk": "Armature|Idle"},
	"pet_carving": {"name": "Whittle", "from": "carving", "source": "Working the carving bench", "path": "res://assets/kaykit/Rogue_Hooded.glb", "scale": 0.42, "bare": true},
}


static func all_ids() -> Array:
	return COMBAT + SKILLING
