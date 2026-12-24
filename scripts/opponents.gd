class_name Opponents
extends RefCounted
## Who you can fight. They play by the same rules as you and get no extra energy:
## the difference is in how they build, aim and defend, and in how fast they decide.
##
## think = pause between two buildings, fire = how long it waits with loaded cannons,
## react = how fast a shield goes up, shield and smart = chance to defend and to aim at a building,
## rift = chance to go for the crystal, volley = holds fire until this many cannons are loaded,
## mix = keeps its buildings roughly in this proportion.
const ALL := [
	{
		"name": "Old Barnacle", "role": "Defender", "stars": 1, "reality": 1,
		"color": Color("35b8e8"), "skin": Color("8fd0f5"),
		"hello": "Old Barnacle: \"My shields never sleep, matey.\"",
		"wins": "\"You can't sink an old sailor.\"",
		"loses": "\"Arr. My planet has sprung a leak.\"",
		"skill": {
			"think": Vector2(4.5, 9.0), "fire": Vector2(3.5, 8.0), "react": Vector2(0.8, 2.0),
			"shield": 0.6, "smart": 0.5, "rift": 0.25, "volley": 1,
			"mix": {Balance.Kind.CANNON: 1.2, Balance.Kind.SOLAR: 1.0, Balance.Kind.HOUSE: 1.0},
		},
	},
	{
		"name": "Captain Blaze", "role": "Attacker", "stars": 2, "reality": 2,
		"color": Color("ff6a3a"), "skin": Color("ffb48a"),
		"hello": "Captain Blaze: \"Fire first, think later!\"",
		"wins": "\"Ha! Never stood a chance!\"",
		"loses": "\"Impossible! I had more rockets!\"",
		"skill": {
			"think": Vector2(2.0, 4.5), "fire": Vector2(1.0, 3.0), "react": Vector2(1.4, 2.8),
			"shield": 0.15, "smart": 0.35, "rift": 0.5, "volley": 1,
			"mix": {Balance.Kind.CANNON: 2.0, Balance.Kind.SOLAR: 1.0, Balance.Kind.HOUSE: 1.0},
		},
	},
	{
		"name": "Lucky Quill", "role": "Gambler", "stars": 3, "reality": 3,
		"color": Color("c86aff"), "skin": Color("b4f0a0"),
		"hello": "Lucky Quill: \"All or nothing. Shall we?\"",
		"wins": "\"The house always wins, darling.\"",
		"loses": "\"Double or nothing?\"",
		"skill": {
			"think": Vector2(0.4, 1.5), "fire": Vector2(0.3, 1.0), "react": Vector2(0.6, 1.4),
			"shield": 0.45, "smart": 0.6, "rift": 1.0, "volley": 3,
			"mix": {Balance.Kind.CANNON: 1.6, Balance.Kind.SOLAR: 1.3, Balance.Kind.HOUSE: 0.6},
		},
	},
]
