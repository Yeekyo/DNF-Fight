extends "res://dnf/common/mobs/family_lightning.gd"
## 落雷凯诺（55022）：第 1 招 SerialLightning（目标处连续落雷）、第 2 招 AroundLightning（自身周围落雷）原版由程序触发（use = 0），
## 这里按权重 25 / 15（估）由 AI 主动使用。

func setup(s: DnfSummon) -> void:
	lightning(s, 1, 450.0, 25.0)
	lightning(s, 2, 140.0, 15.0)
