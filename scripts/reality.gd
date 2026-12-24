class_name Reality
extends RefCounted
## Each planet comes from its own reality, with its own colours, people and rockets.

const EARTH := {
	"name": "Earth",
	"water": Color("3aa7e0"), "sand": Color("f2d98b"), "grass": Color("6fcf4c"),
	"hill": Color("4aa83f"), "peak": Color("dfe8f2"), "scorch": Color("4a3428"),
	"wall": Color("fff1d6"), "roof": Color("ef5b45"), "door": Color("7a4a2b"),
	"metal": Color("59667f"), "trim": Color("ffcf3f"), "panel": Color("2450a8"),
	"trunk": Color("8a5a34"), "leaf": Color("2f8f3a"),
	"skins": [Color("ffcf9e"), Color("c98a5a"), Color("f5bf94"), Color("8a5636"), Color("e8b088")],
	"shirts": [Color("ff6b4a"), Color("ffd23f"), Color("4f7bff"), Color("ffffff")],
	"air": Color(0.45, 0.8, 1.0), "shot": Color("ffd34d"), "rocket": RocketModels.Style.CLASSIC,
}

const TIDE := {
	"name": "Tide",
	"water": Color("2f6fe0"), "sand": Color("fff0d8"), "grass": Color("5fe0c4"),
	"hill": Color("35b8a6"), "peak": Color("ffffff"), "scorch": Color("23405a"),
	"wall": Color("ffffff"), "roof": Color("3f7be8"), "door": Color("2b4a7a"),
	"metal": Color("4a7290"), "trim": Color("ff9f43"), "panel": Color("1c4fa0"),
	"trunk": Color("c98f6a"), "leaf": Color("ff8f5a"),
	"skins": [Color("9fd8ff"), Color("7fc4f0"), Color("b8e8f0")],
	"shirts": [Color("ff9f43"), Color("ffffff"), Color("ffd84a"), Color("ff6b7a")],
	"air": Color(0.4, 1.0, 0.95), "shot": Color("4ad8ff"), "rocket": RocketModels.Style.GUIDED,
}

const EMBER := {
	"name": "Ember",
	"water": Color("ffb02e"), "sand": Color("8a3a2e"), "grass": Color("f0663a"),
	"hill": Color("c93f2e"), "peak": Color("ffe0a0"), "scorch": Color("33161a"),
	"wall": Color("ffe6c4"), "roof": Color("4a3550"), "door": Color("5a2230"),
	"metal": Color("4d4450"), "trim": Color("ffd23a"), "panel": Color("2f5f9a"),
	"trunk": Color("5a2f2a"), "leaf": Color("ffc83f"),
	"skins": [Color("ffb27a"), Color("e8875a"), Color("ff9f80")],
	"shirts": [Color("3a3550"), Color("ffd23a"), Color("fff1d6"), Color("2fb0a0")],
	"air": Color(1.0, 0.55, 0.3), "shot": Color("ff5a3a"), "rocket": RocketModels.Style.BOMB,
}

const DUSK := {
	"name": "Dusk",
	"water": Color("ff8a2b"), "sand": Color("5b3a66"), "grass": Color("a14ad0"),
	"hill": Color("7a33ad"), "peak": Color("ffb3f0"), "scorch": Color("22122e"),
	"wall": Color("d9c6ff"), "roof": Color("2fc7b0"), "door": Color("3a2150"),
	"metal": Color("3f3355"), "trim": Color("ff5f8a"), "panel": Color("12877f"),
	"trunk": Color("40294f"), "leaf": Color("ff5f8a"),
	"skins": [Color("9df2a0"), Color("7fdc9a"), Color("c0f29a")],
	"shirts": [Color("5a3a8a"), Color("ff5f8a"), Color("2fc7b0"), Color("f0e6ff")],
	"air": Color(1.0, 0.45, 0.85), "shot": Color("ff5fb0"), "rocket": RocketModels.Style.DART,
}

const ALL := [EARTH, TIDE, EMBER, DUSK]
