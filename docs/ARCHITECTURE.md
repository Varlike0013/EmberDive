# 架构设计：继承体系与 Godot 工程结构

> 状态：v0.1
> 目标引擎：Godot 4.x（GDScript）
> 核心原则：**用继承表达"是什么"，用字段表达"有多少"**。角色差异、技能差异靠子类实现，避免一刀切的冗余字段。

---

## 1. 为什么用继承

问题示例：如果把箭矢字段放进角色基类，盗贼也会有一个永远用不到的 `arrows` 字段——这就是"一刀切"的冗余。

解决：
- **基类**只放所有成员都有的东西。
- **子类**只放自己特有的字段与行为。
- 通用系统（战斗、抽牌、结算）面向**基类编程**，不关心具体是盗贼还是弓手。

---

## 2. 数据层继承（Resource）

所有静态数据用 `.tres` Resource，通过 `class_name` + `extends` 形成继承树。

### 2.1 角色数据继承树

```
HeroData (Resource)                    # 基类：所有角色通用
├── RogueData extends HeroData          # 盗贼：金币概率、破重甲
└── ArcherData extends HeroData         # 弓手：箭矢、命中层数
```

**HeroData（基类字段）**
- `id`, `name`, `role`, `level`
- `max_hp`, `physical_power`, `armor`, `armor_type`, `arcane_power`, `resistance`
- `preferred_slot`, `passive`, `passive_desc`
- `cards`, `cards_per_turn`, `carry_min`, `carry_max`, `action_points_per_turn`
- `equip_slots`, `stress_cap`, `frail_debuff`, `tags`, `art_key`

**RogueData（特有字段）**
- `gold_chance` : float
- `gold_amount` : int
- `heavy_armor_bonus` : float（0.15）

**ArcherData（特有字段）**
- `arrows_per_turn` : int（2）
- `hit_damage_per_stack` : float（0.05）

### 2.2 卡牌数据继承树

```
CardData (Resource)                    # 基类：所有卡牌通用
├── ArcherCardData extends CardData     # 弓手卡：箭矢消耗
└── (后续) HexerCardData 等             # 其他职业按需扩展
```

**CardData（基类字段）**
- `id`, `name`, `owner_hero_id`, `unlock_level`
- `type`, `damage`（数组）, `cost`, `weight`
- `position`, `target`, `effect_id`, `value`
- `keywords`, `tags`, `rarity`, `mastery_per_point`, `art_key`

**ArcherCardData（特有字段）**
- `arrow_cost` : int（远射/连射/穿甲 = 1，标记 = 0）

> 盗贼卡直接用 `CardData`，没有任何额外字段。
> 只有当某职业出现**独有资源消耗**时，才为其建卡子类。

---

## 3. 运行时层继承

数据 Resource 负责"静态配置"，运行时对象负责"状态与行为"。同样用继承。

### 3.1 角色运行时继承树

```
Hero (RefCounted / Node)               # 基类：hp、压力、行动点、供牌、出牌
├── Rogue extends Hero                  # 盗贼：攻击掷金币、破重甲加成
└── Archer extends Hero                 # 弓手：箭矢池、命中层数
```

**Hero（基类行为）**
- 初始化：从对应 HeroData 读取属性
- `on_turn_start()`：获得行动点、按权重供牌
- `play_card(card)`：校验行动点 → 扣点 → 执行效果
- `take_damage()` / `gain_stress()`：受伤与压力
- `get_cards()`：按权重抽牌（读 `CardData.weight`）

**Rogue（覆写 / 扩展）**
- `on_attack_hit(target)`：掷概率获金币；若目标 `armor_type == 重甲`，追加 15% 无视护甲伤害
- 特有状态：无（金币直接进局内金钱）

**Archer（覆写 / 扩展）**
- 特有状态：`arrows: int`, `hit_stacks: int`
- 覆写 `on_turn_start()`：先恢复箭矢（调用 super），再处理命中层数
- 覆写 `can_play_card(card)`：检查 `arrow_cost` 是否足够
- 覆写 `play_card(card)`：扣箭矢 → 执行 → 命中则叠层
- `get_next_arrow_damage_mult()`：`1 + hit_stacks × 0.05`

### 3.2 卡牌运行时继承树

```
Card (RefCounted)                      # 基类：结算伤害、技能加点、tag 查询
└── ArcherCard extends Card             # 弓手卡：携带 arrow_cost
```

> 多数卡的行为差异通过 `effect_id` 映射到函数，不需要每张卡建一个子类。
> 只有涉及**独有资源消耗**（如箭矢）时才建子类。

---

## 4. 多态：通用系统如何面向基类编程

### 4.1 战斗系统不关心具体职业

```gdscript
# BattleScene 中
for hero in party:            # party: Array[Hero]
    hero.on_turn_start()      # 多态：盗贼/弓手各自处理

var card = hero.draw_card()
if hero.can_play_card(card):  # 多态：弓手检查箭矢，盗贼只检查行动点
    hero.play_card(card)      # 多态：各自结算
```

- `can_play_card()` 在基类只检查行动点；弓手覆写后追加箭矢检查，并调用 `super`。
- 战斗系统只调用基类接口，不需要 `if hero is Archer` 这种分支。

### 4.2 伤害结算面向数据

```gdscript
func resolve_damage(attacker: Hero, card: CardData, target) -> void:
    var base = card.value + attacker.skill_points[card.id] * card.mastery_per_point
    var equip_bonus = EquipmentSystem.get_bonus(attacker, card)
    var artifact_bonus = ArtifactSystem.get_bonus(card.tags)
    # 逐段结算 damage 数组
    for seg in card.damage:
        var dmg = base + equip_bonus + artifact_bonus
        if seg.type == "物理":
            dmg += attacker.data.physical_power - target.armor
        elif seg.type == "魔法":
            dmg += attacker.data.arcane_power - target.resistance
        # 真实：不加减
        target.take_damage(max(0, dmg))
```

- 顺序固定：**加点 → 基础 → 装备 → 神器 → 属性减免**（见 `docs/CARDS.md` 第 4.4 节）。
- 盗贼的破甲加成在 `Rogue.on_attack_hit()` 中追加，不污染通用结算函数。

---

## 5. 新增角色 / 技能的流程

**新增角色**（如守墓人）：
1. 建 `GuardianData extends HeroData`，只填特有字段（如格挡率）。
2. 建 `Guardian extends Hero`，实现其被动行为。
3. 把新角色加入 `Database.gd` 的资源注册表。
4. 通用战斗 / 抽牌 / 结算**无需改动**。

**新增技能**：
1. 若用基类字段就能表达 → 直接建一张 `CardData` 资源。
2. 若需要独有资源消耗 → 建 `XxxCardData extends CardData`，加特有字段，并建对应运行时子类。
3. 效果通过 `effect_id` 注册到效果表，不改结算框架。

---

## 6. 工程目录结构

```
res://
├── autoload/
│   ├── MetaState.gd          # 局外：金钱、素材、装备、角色等级/天赋、旅馆、最深深度、压力
│   ├── GameState.gd          # 局内：队伍、牌组、祝福、诅咒、神器、压力、深度
│   ├── RunManager.gd         # 流程：据点 → 深度 → 地图 → 战斗 → 奖励/撤离
│   ├── Database.gd           # 加载并注册所有 Resource
│   └── EventBus.gd           # 流程事件总线（战斗开始/结束、奖励、撤离等）
├── data/
│   ├── heroes/               # HeroData / RogueData / ArcherData (.tres)
│   ├── cards/                # CardData / ArcherCardData (.tres)
│   ├── enemies/              # EnemyData (.tres)
│   ├── equipment/            # EquipmentData (.tres)
│   ├── artifacts/            # ArtifactData (.tres)
│   ├── materials/            # MaterialData (.tres)
│   ├── talents/              # TalentData (.tres)
│   └── depths/               # DepthData (.tres)
├── entities/
│   ├── heroes/
│   │   ├── Hero.gd           # 基类
│   │   ├── Rogue.gd
│   │   └── Archer.gd
│   └── cards/
│       ├── Card.gd           # 基类
│       └── ArcherCard.gd
├── systems/
│   ├── TurnController.gd     # 回合阶段
│   ├── PositionSystem.gd     # 4 槽位、击退、邻接
│   ├── DeckSystem.gd         # 权重抽牌、手牌上限、弃牌、技能加点读取
│   ├── EquipmentSystem.gd    # 槽位、共鸣、卡牌效果改写
│   ├── ResonanceSystem.gd    # 共鸣条件匹配
│   ├── ModifierSystem.gd     # 祝福 / 诅咒
│   ├── StressSystem.gd       # 局内压力
│   ├── InnSystem.gd          # 局外恢复
│   ├── TalentSystem.gd       # 天赋树
│   ├── DepthSystem.gd        # 深度地图
│   ├── ArtifactSystem.gd     # 神器，按 tag 定向
│   ├── TagSystem.gd          # tag 查询
│   ├── PassiveSystem.gd      # 被动效果分发
│   ├── EffectSystem.gd       # effect_id → 效果函数（卡牌/神器/天赋/共鸣统一调用）
│   └── EnemyAI.gd            # 意图生成
├── scenes/
│   ├── Hub/                  # 据点、锻造、天赋、旅馆、进局选牌
│   ├── Map/                  # 深度地图
│   ├── Battle/               # 一线战斗
│   └── UI/                   # 手牌、PartyUI/HeroPanel（bind hero signal）、奖励、结算
└── assets/art/cards/         # AI 生成的 2D 卡面（见 docs/ART.md）
```

---

## 7. 需要先落地的基类接口

实现时建议先写这几个基类方法，再写子类：

| 类 | 方法 | 作用 |
|---|---|---|
| `Hero` | `on_turn_start()` | 恢复行动点、按权重供牌 |
| `Hero` | `can_play_card(card) -> bool` | 校验行动点（子类可扩展箭矢等） |
| `Hero` | `play_card(card)` | 扣资源、执行效果 |
| `Hero` | `draw_card() -> CardData` | 按 `weight` 加权随机 |
| `Hero` | `take_damage(amount, type)` | 按护甲类型/护甲值结算 |
| `Card` | `compute_base_damage()` | 加点后的基础伤害 |
| `Card` | `get_total_bonus()` | 装备 + 神器加成 |
| `Card` | `resolve(target)` | 逐段结算 `damage` |

---

## 8. 设计约束

- **通用系统只面向基类编程**，禁止在 `BattleScene` / `TurnController` 里写 `if hero is Archer` 这类分支。
- **角色特有字段只能放子类**：盗贼不应有 `arrows`，弓手不应有 `gold_chance`。
- **卡特有字段同理**：盗贼卡不应有 `arrow_cost`。
- 继承层级**不超过 2 层**（基类 → 子类），避免深层继承难以维护。
- 效果差异优先用 `effect_id` 数据驱动，其次才用子类覆写。

---

## 9. 架构决策（已定）

1. ✅ 运行时角色用 **`RefCounted`**（纯数据行为，不挂场景树）。
2. ✅ 效果放独立 **`EffectSystem.gd`**（`effect_id` 映射，便于扩展）。
3. ✅ 技能加点状态存 **`MetaState`**（全局，进局时读取）。

---

## 10. RefCounted 角色与场景 UI 的通信

> 核心问题：角色是 `RefCounted`，不进场景树、没有 `_ready` / `_process`、不能 `@onready` 找节点。
> 血条、行动点灯等 UI 是 `Control` 节点。两者如何联动？

### 10.1 方案：角色持有 signal，UI 绑定角色

- **角色（`RefCounted`）定义并发出 signal**，不引用任何 UI 节点。
- **UI（`Control`）负责监听**，通过 `bind(hero)` 连接角色 signal。
- 中间由 `BattleScene` 在创建队伍时完成绑定。
- 角色完全不知道 UI 的存在 → 数据层与表现层解耦。

### 10.2 Hero 需要定义的 signal

```gdscript
# Hero.gd (RefCounted)
signal hp_changed(current: int, maximum: int)
signal ap_changed(current: int, maximum: int)
signal stress_changed(current: int, cap: int)
signal arrows_changed(current: int)          # 仅 Archer，基类可定义空实现
signal hit_stacks_changed(stacks: int)       # 仅 Archer
signal died()
signal collapsed()
```

- 角色状态变化时 `emit_signal`（如 `take_damage()` 后发 `hp_changed`）。
- 基类定义通用 signal；子类可追加自己的（如弓手的箭矢 / 命中层数）。
- 注意：`RefCounted` **可以**定义 signal，只是不能挂到场景树上；外部对象照样能 `connect`。

### 10.3 UI 层设计

```
PartyUI (Control)
├── HeroPanel_1 (Control)  ← bind(hero_1)
├── HeroPanel_2 (Control)  ← bind(hero_2)
├── HeroPanel_3 (Control)
└── HeroPanel_4 (Control)
```

**HeroPanel.gd**（每个角色的状态面板）：
```gdscript
extends Control

@onready var hp_bar: TextureProgressBar = $HpBar
@onready var ap_lights: Node = $ApLights
@onready var stress_bar: TextureProgressBar = $StressBar
@onready var arrows_label: Label = $ArrowsLabel

func bind(hero: Hero) -> void:
    hero.hp_changed.connect(_on_hp_changed)
    hero.ap_changed.connect(_on_ap_changed)
    hero.stress_changed.connect(_on_stress_changed)
    # 子类特有 signal 用 has_signal 检查
    if hero.has_signal("arrows_changed"):
        hero.arrows_changed.connect(_on_arrows_changed)
    if hero.has_signal("hit_stacks_changed"):
        hero.hit_stacks_changed.connect(_on_hit_stacks_changed)
    # 初始化显示
    _on_hp_changed(hero.hp, hero.data.max_hp)
    _on_ap_changed(hero.ap, hero.ap_cap)

func _on_hp_changed(current: int, maximum: int) -> void:
    hp_bar.max_value = maximum
    hp_bar.value = current
```

- 用 `hero.has_signal("arrows_changed")` 判断是否连接子类特有 signal，UI 不需要知道具体是盗贼还是弓手。
- 弓手面板可以选择显示箭矢 / 命中层数，盗贼面板不显示——通过信号有无自动适配。

### 10.4 血条与行动点灯的实现

**血条**：
- 节点：`TextureProgressBar`（前景 / 背景纹理）。
- 监听 `hp_changed(current, maximum)` → 设置 `max_value` 和 `value`。
- 可加平滑动画（Tween 补间 `value`），不影响数据层。

**行动点灯**：
- 节点：一组 `TextureRect`（如 5 个灯，对应 AP 上限 5）。
- 监听 `ap_changed(current, maximum)`：
  - 前 `current` 个灯设为"亮"纹理，其余设为"暗"纹理。
  - 超过当前上限的灯隐藏（因为上限可能随累积变化）。
- 而不是用一个数字 Label——灯更直观反映"角色自己的 AP"。

**压力条**：
- 节点：`TextureProgressBar`，监听 `stress_changed(current, cap)`。
- `cap` 可变（角色/装备/建筑加成），所以 `max_value` 也要随信号更新。

**弓手箭矢 / 命中层数**（可选显示）：
- `arrows_label` 监听 `arrows_changed` → 显示"箭矢 ×N"。
- 命中层数可用小图标或数字，监听 `hit_stacks_changed`。

### 10.5 绑定时机

```
BattleScene._ready():
    party = RunManager.get_party()          # 拿到 Array[Hero]
    for i in range(party.size()):
        var panel = party_ui.get_panel(i)
        panel.bind(party[i])                # UI 连接角色 signal
```

- 每次进入战斗重新绑定（角色对象可能重生）。
- 角色对象释放时 UI 自动断开（GDScript signal 连接会随对象释放失效）。

### 10.6 为什么不用全局 EventBus 做状态更新

- `EventBus` 适合**跨场景的离散事件**（如"战斗结束"、"获得神器"）。
- 血条 / AP 这类**高频状态同步**用角色自身 signal 更直接：
  - 不需要带 `hero_id` 区分是谁。
  - 不会有"UI 收到事件但不知道对应哪个角色"的问题。
  - 绑定关系清晰，调试容易。
- 约定：**状态同步走角色 signal；流程事件走 EventBus**。

### 10.7 EventBus 保留的职责

- `battle_started`、`battle_ended`、`card_played`、`turn_started`
- `reward_chosen`、`artifact_gained`、`run_ended`
- 这些是"发生了什么"，不是"某角色的数值变成多少"。

---

## 11. EffectSystem.gd 设计

- 独立的 autoload / 系统类，集中处理 `effect_id` → 效果函数。
- 卡牌、神器、天赋、共鸣都通过 `effect_id` 调用它，避免效果逻辑散落在各脚本。

```gdscript
# EffectSystem.gd
func apply(effect_id: String, ctx: Dictionary) -> void:
    match effect_id:
        "backstab":    _backstab(ctx)
        "gain_block":  _gain_block(ctx)
        "volley":      _volley(ctx)
        # ...
```

- `ctx` 上下文包含：施放者 `Hero`、目标、卡牌 `CardData`、伤害构成、加成值等。
- 新增效果 = 加一个 `match` 分支 + 一个私有函数，不改卡牌 / 角色代码。
- 与 `TagSystem` 配合：神器 / 装备的 tag 加成在 `EffectSystem` 结算前注入 `ctx`。

---

## 12. MetaState 职责

- 全局 autoload，保存**跨局持久数据**：
  - 金钱、无限素材背包、装备库存
  - 角色解锁 / 等级 / 天赋节点 / 技能加点
  - 旅馆等级、角色压力 / 虚落
  - 最深深度
- **技能加点状态存这里**，进局时 `Hero` 从 `MetaState` 读取：`skill_points[hero_id][card_id]`。
- 局内临时状态（祝福 / 诅咒 / 神器 / 当前 AP / 箭矢）存 `GameState` 或角色运行时对象，不写回 `MetaState`。
