# 美术规范：AI 绘制 2D 卡面

> 状态：v0.1，供修改
> 方向：AI 生成 2D 卡面为主，统一风格后批量产出
> 关联：`docs/DESIGN.md`、`docs/CARDS.md`

---

## 1. 风格锚定（Style Anchor）

在批量生成前，先确定**一份不可动摇的风格基线**，所有后续生成都以此为参照。

### 1.1 视觉关键词（建议基线，可改）

| 维度 | 基线 |
|---|---|
| 整体风格 | 暗黑奇幻插画，略带哥特气息 |
| 画风 | 手绘感厚涂 / 半写实，非像素、非纯卡通 |
| 色彩 | 低饱和暗色调 + 少量高饱和强调色（按伤害类型区分） |
| 光影 | 强明暗对比，戏剧性打光 |
| 构图 | 角色/主体居中偏上，留出下方文字区 |
| 画质 | 细腻但不过度锐化，统一笔触质感 |

### 1.2 伤害类型配色（与玩法绑定）

| 伤害类型 | 主色 | 视觉暗示 |
|---|---|---|
| 物理 | 铁灰 / 暗红 | 金属、血、冷兵器 |
| 魔法 | 幽蓝 / 紫 | 符文、雾气、法阵 |
| 真实 | 苍白 / 金白 | 圣光、灵魂、无属性 |
| 无（守护/辅助） | 石灰 / 暖褐 | 盾牌、光环、药剂 |

> 配色需和 `docs/CARDS.md` 的 `damage_type` 字段一一对应，玩家一眼能看出牌的属性。

### 1.3 风格锚定图（Style Reference）

- 先生成 **3–5 张基准图**，人工挑选最符合基线的 1 张作为 `style_anchor.png`。
- 之后所有生成都以该图为风格参考（图生图 / 风格参考功能）。
- 基准图确定后**不要轻易更换**，否则整批卡面风格会漂移。

---

## 2. 卡面规格

| 项目 | 规格 |
|---|---|
| 画布尺寸 | **512 × 768（竖版卡牌）** ✅ 已定 |
| 卡面结构 | **两层**：边框 + 内容（内容自带背景）✅ 已定 |
| 主体区域 | 内容区上方 70%，下方 30% 留给卡名 / 费用 / 描述 |
| 安全边距 | 内容区四周留 5% 空白，避免主体被裁切 |
| 输出格式 | PNG；边框与内容**分层输出**，便于复用边框 |
| 文件命名 | 内容：`card_{hero_id}_{card_id}.png`；边框：`frame_{rarity}.png` |
| 存放路径 | `res://assets/art/cards/content/` 与 `res://assets/art/cards/frames/` |

### 2.1 卡面分层说明

- **边框层（frame）**：不改变，按稀有度区分（普通 / 稀有 / 史诗）。PNG 透明底，只画边框。
- **内容层（content）**：卡牌插画，**自带背景**（不是透明底），AI 生成的部分就是这一层。
- 合成方式：Godot 中 `TextureRect`（内容）+ `TextureRect`（边框）叠放，边框在上。
- 好处：边框做一次即可复用，AI 只需生成内容层，且换稀有度不用重画卡面。

---

## 3. 提示词模板

### 3.1 通用结构

```
[风格锚定参考] + [主体描述] + [伤害类型配色] + [构图要求] + [负面提示词]
```

> 风格基线尚未确定，以下提示词示例中的风格描述（如 `dark fantasy`、`hand-painted`）仅为占位，定稿后替换。

### 3.2 示例：背刺（物理 / 盗贼，内容层）

**正向**
```
[风格基线占位], consistent with style reference,
a cunning rogue striking with a dagger in shadow, dim torchlight, iron gray and dark red tones,
character centered, full illustrated background, lower area kept simple for text overlay,
dramatic lighting, detailed texture
```

**负面**
```
text, watermark, card frame, border, blurry, extra limbs
```

> 注意：内容层**自带背景**，不要再写 `transparent background`；边框由单独的 frame 层负责，提示词里不要生成边框。

### 3.3 按角色建立提示词前缀

每个角色固定一段**角色描述前缀**，保证同一角色的牌面人物一致：

| 角色 | 提示词前缀（示例） |
|---|---|
| 盗贼 | `a cunning rogue in dark leather, iron gray and crimson tones` |
| 弓手 | `a slender archer in a hood, muted green and steel tones` |
| 守墓人（后续） | `a stern gravekeeper in worn dark armor, iron gray tones` |
| 斩首者（后续） | `a rugged executioner with a heavy blade, blood red accents` |
| 咒师（后续） | `a hooded hexer with glowing arcane runes, violet and blue tones` |
| 医者（后续） | `a gentle healer in pale robes, warm amber and stone tones` |

> 前缀存在 `docs/ART.md`，生成时直接复制，避免每次重写出入。

---

## 4. 批量生成流程

1. **定风格锚定图** → 确认 `style_anchor.png`（风格基线待定后再做）
2. **做边框图层** → 按稀有度做 3 张 `frame_{rarity}.png`（透明底，非 AI 生成）
3. **建角色前缀表** → 每个角色一段固定描述
4. **逐卡写主体描述** → 从 `docs/CARDS.md` 的"效果"列提炼画面
5. **按模板生成内容层** → 每卡先出 4 张候选，人工选 1，尺寸 512×768
6. **后期统一** → 裁切到 512×768、调色、去瑕疵、统一亮度/对比度
7. **入库命名** → 内容层放 `content/`，边框层放 `frames/`
8. **Godot 导入** → 设置为 2D 纹理，关闭 mipmap（卡面缩放固定）

---

## 5. 一致性检查清单

- [ ] 同一角色的多张卡，人物长相/服装是否一致
- [ ] 同一伤害类型的卡，主色是否统一
- [ ] 内容区下方文字区是否留足
- [ ] 内容层为 512×768、自带背景（无边框、无透明底）
- [ ] 边框层透明底，按稀有度正确对应
- [ ] 是否有 AI 常见的畸变（多手指、脸崩、文字乱码）
- [ ] 整体亮度/对比度是否一致
- [ ] 命名与 `card_{hero_id}_{card_id}.png` / `frame_{rarity}.png` 规则是否匹配

---

## 6. 其他美术资源（后续）

当前只定卡面，其余资源可沿用同一风格锚定：

- 角色立绘（据点 / 战斗）
- 敌人立绘
- 装备图标
- 神器图标
- 地图节点图标
- UI 背景与边框

> 这些可以等卡面风格稳定后再批量生成，避免同时铺开导致风格失控。

---

## 7. 参数确认状态

**已定：**
- ✅ 卡面尺寸：**512 × 768 竖版**
- ✅ 卡面结构：**边框 + 内容（内容自带背景）**，分层输出

**暂不确定（后续再定）：**
- ⏳ 风格基线：是否采用"暗黑奇幻厚涂 / 半写实"？还是换别的？
- ⏳ AI 绘图工具：使用哪个？（影响是否支持风格参考 / 图生图）

---

## 8. 当前缺失素材与占位清单

> 约定：实现阶段遇到素材缺失时，先生成**纯色占位 PNG**（尺寸按使用场景确定）并登记在此表；后期用正式美术**覆盖同名文件**即可，无需改代码。

| 占位文件 | 尺寸 | 占位色 | 作用 | 当前状态 | 替换要求 |
|---|---|---|---|---|---|
| `assets/art/backgrounds/battle_bg_placeholder.png` | 1280 × 720 | `#2B2926`（深灰褐，RGBA） | 局内战斗场景全屏背景。`scenes/Battle/BattleScene.tscn` 的 `Background` 节点以 `STRETCH_SCALE` 拉伸铺满视口 | ✅ 已生成纯色占位，等待替换 | 用正式战斗背景覆盖同名文件；建议 16:9、暗黑奇幻风格，画面中部/下部留白，避免遮挡角色、敌人与手牌 UI |
| `map_background.png`（原临时引用） | 64 × 64 | — | 曾被临时当作战斗背景 | ❌ 已移除引用，文件已不存在 | 无需恢复；若要复用，请放到 `assets/art/backgrounds/` 并更新 `BattleScene.gd` 的 `BG_PATH` |
| `assets/art/portraits/hero_rogue_placeholder.png` | 256 × 256 | `#592E2E`（暗红） | 盗贼角色卡立绘 | ✅ 已生成纯色占位，等待替换 | 覆盖同名文件；暗黑地牢风格半身像，头部居中，四周留 5% 安全边距 |
| `assets/art/portraits/hero_archer_placeholder.png` | 256 × 256 | `#2E4C38`（暗绿） | 弓手角色卡立绘 | ✅ 已生成纯色占位，等待替换 | 同上 |
| `assets/art/portraits/enemy_skeleton_placeholder.png` | 256 × 256 | `#8A8575`（骨灰） | 骷髅兵敌人卡立绘 | ✅ 已生成纯色占位，等待替换 | 覆盖同名文件；敌人半身像，风格与角色一致但更冷硬 |
| `assets/art/portraits/enemy_stone_golem_placeholder.png` | 256 × 256 | `#6B6E7A`（石灰） | 石像鬼敌人卡立绘 | ✅ 已生成纯色占位，等待替换 | 同上 |
| `assets/art/portraits/portrait_placeholder.png` | 256 × 256 | `#383840`（深灰） | 未配置专属立绘的角色/敌人兜底图 | ✅ 已生成纯色占位 | 新增角色时优先生成同名专属立绘，未生成前自动回退到此图 |
| `assets/art/cards/card_art_placeholder.png` | 96 × 96 | `#332E29`（深褐） | 手牌卡面插画占位，显示在卡牌中部 | ✅ 已生成纯色占位，等待替换 | 用正式卡面覆盖同名文件；保持 2:3 卡面比例，主体居中，避免文字区被遮挡 |

### 8.1 尚未制作、但当前不阻塞的素材

| 素材 | 建议尺寸 | 作用 | 当前处理 |
|---|---|---|---|
| 角色/敌人卡边框 | 9-slice | 角色卡外框（暗黑地牢风格） | 当前用 `StyleBoxFlat` 代码绘制（深色底 + 铜色描边），无图片依赖 |
| 卡面内容层 / 边框层 | 512 × 768 | 手牌图标 | 测试场景手牌用 96×144 完整卡面 + 96×96 插画占位；正式卡面按此规格替换 |
| AP 灯 / 血条纹理 | 32 × 32 / 9-slice | 角色状态表现 | 暂用 `ProgressBar` + `Label`，无图片依赖 |

> 后续若要接入以上素材，请按表中尺寸生成纯色占位并补充到本节，再用正式美术覆盖。

---

## 9. 战斗 UI 风格参考（已定）

- **布局框架参考《杀戮尖塔》**：战场是**一条直线**，但不固定槽位数。每个单位自带 `row`（前排/后排）和 `slot`（该排序号），界面只按存活单位动态生成前后排与每排槽位，不显示空槽。排列顺序为我方后排→我方前排→敌方前排→敌方后排；手牌在底部，**结束回合按钮固定在视口右侧垂直中点**。
- **死亡收缩**：单位死亡后同侧存活单位紧凑重排，每排从 1 开始编号；前排全灭时后排整体升为前排。坐标变化会改变攻击距离，规则见 `docs/CARDS.md` 距离模型。
- **角色呈现参考《暗黑地牢》**：角色与敌人都以**带边框的卡牌**展示，包含立绘区、带色血条、压力条、行动点/命中层数与敌人意图。卡面**不显示前/后排文字**，只显示离中点的距离（如“距中 1”）；行动点只放在角色卡上，不在底部重复显示。
- **边框实现**：当前用 `StyleBoxFlat` 绘制深色底 + 铜色/暗红描边（我方铜色、敌方暗红），无图片依赖；后期可替换为 9-slice 边框纹理。
- **立绘**：使用第 8 节登记的 256×256 纯色占位图，按 `id` 自动选择，未配置的角色回退到 `portrait_placeholder.png`。
- **手牌区**：`scenes/Battle/HandZone.tscn` 独立场景，负责手牌的扇形排布、卡牌尺寸与间距。默认卡牌尺寸 **180×255**，`card_size` / `fan_angle` / `card_spacing` / `arc_lift` 均为导出参数，可在 Inspector 调整。手牌以**底边中点**为排列中心，轻微重叠并呈**微微扇形**；悬停放大抬起，拖到敌人/队友出牌，单击仍可默认出牌。
- **手牌卡**：`scenes/Battle/HandCard.tscn` 是游戏内实际使用的手牌（原 `SmallCard.tscn`），**原生尺寸 180×255**，字体与边框按实际像素绘制，不缩放 `600×840` 设计稿，避免文字和边框模糊。支持悬停、拖拽与右键详情信号。
- **详情卡**：`scenes/Battle/HandCardInfo.tscn` 是右键查看的完整信息卡（原 `BigCard.tscn`），保留 `600×840` 卡面设计；悬停时不再放大或抬起。`TagRegion` 中的标签行来自独立场景 `scenes/Battle/TagLine.tscn`，运行时按卡牌 `tags` 数量实例化多行。右键不再新建详情卡，而是更新并显示 `BattleScene.tscn` 中 `UI/DetailOverlay/HandCardInfo` 已有实例；按 **1600×900** 视口居中，最大缩放 **0.75**，左键或 Esc 关闭；原 `CardInfoPanel` 已删除。
- **战斗场景布局**：`BattleScene.tscn` 按绘制区域分为 `Background`、`TopLayer`（标题/回合/ID）、根节点的 `TopRightLayer`（设置/重开/结束回合、弃牌区、手牌状态）、`MidLayer`（`PlayerUnits` / `EnemyUnits` 双方单位区 + `SourceMarker` 来源箭头）、`HandLayer`（`BattleLog` + `HandZone`）和 `UI`（详情卡覆盖层）。所有节点均使用英文命名，中文仅用于显示文案；`BattleScene.gd` 的 `_build_layout()` 只绑定这些已有节点。`EndTurnButton` 保持原坐标，`SettingsButton` 暂为占位，背景铺满视口。
- **丢弃区**：`TopRightLayer/DiscardZone` 默认隐藏，只有拖拽卡牌进入区域时才显示红色边框区域；松开鼠标即从 `hand` 移除卡牌并刷新手牌，离开或取消拖拽后重新隐藏。`TopRightLayer/HandStatusLabel` 实时显示当前手牌数（上限 10）。
- **卡牌与角色绑定**：`HandZone.owner_resolver` 按 `CardData.owner_hero_id` 找到来源 `Hero` 并传入 `HandCard`；手牌可读取角色的行动点与物理攻击力。行动点不足以支付费用时，手牌费用数字变红；AP 变化会通过 `_refresh_all()` 实时刷新。悬停手牌时，`MidLayer/BattlefieldMargin/BattlefieldContent/SourceMarker` 会移动到来源角色卡上方显示“▼”。
- **结束回合**：`EndTurnButton` 点击后禁用以避免重复结算，`_start_turn()` 在新回合重新启用，修复了只能点击一次的问题。
- **角色卡**：`scenes/Battle/HeroCard.tscn` 与 `EnemyCard.tscn` 是两个独立场景，分别绘制角色与敌人；`UnitCard.gd` 保留为共同基类（`Control`），负责立绘、名称、距中、血条、Hplayer/Aplayer 边框、BuffLayer 与边框等共享逻辑。两张卡根节点统一为 **162×326**（`custom_minimum_size` 与 offset 一致），并在 `UnitCard._ready()` 中显式设为 `SIZE_SHRINK_BEGIN`，防止战斗 HBoxContainer 拉伸。根节点下分 `CardPanel` 卡面与独立的 `BuffLayer` 覆盖层；卡面内是 **150×225** 立绘与 HP/AP 或 HP/护甲分栏。`CardPanel` 的 `StyleBoxFlat` 不再额外添加内容边距（内边距由 `MarginContainer` 负责），HBox 分栏间距为 0、上下内边距为 3，因此卡面最小尺寸恰好是 **162×326**，不会像之前那样因双倍边距变成 170×332。`CardPanel` 用锚点铺满根节点，不能再用固定 offset 或负 `offset_left/right/bottom`。
- **Buff 显示**：`scenes/Battle/BuffIcon.tscn` 是可复用图标场景，显示 buff 图标与层数，悬停时弹出展开说明。卡外的 `BuffLayer` 使用 4 列 `GridContainer` 自动排布（双方一致）；`UnitCard.set_buffs()` 对容器子节点不手动设置位置，只有普通 `Control` 才按 34px 间距排布。BuffLayer 不属于卡面布局，因此 buff 数量不同不会撑大卡牌，也不会让无 buff 的单位出现空行。HP/AP 文字节点删除时脚本会安全跳过，不再中断 buff 渲染。
- **Buff 来源**：单位 `data.tags` 会通过 `BUFF_TAGS` 映射成角色专属初始 buff（敏捷/远程/重甲/亡灵等）；战斗中还会显示我方临时护甲与金钱、敌方护甲、箭矢与标记层数。
- **TAG 与 Buff 文案**：`data/i18n/zh_CN.json` 保存带 `%s` 占位符的 tag 与 buff 文案模板，`data/tags_values.json` 单独保存 tag 数值；`scripts/TagInfoDB.gd` 负责按语言加载并格式化。后期多语言只需新增/修改对应语言的 JSON，数值文件可共用。
- **代码结构**：手牌区、手牌卡、详情卡、标签行、Buff 图标、角色卡、敌人卡分别是 `scenes/Battle/HandZone.tscn`、`HandCard.tscn`、`HandCardInfo.tscn`、`TagLine.tscn`、`BuffIcon.tscn`、`HeroCard.tscn`、`EnemyCard.tscn` 独立场景（各带同名脚本），可在编辑器中单独打开，也可在自测里 `instantiate()` 后单卡验证。
- **测试结构**：`tests/TestSuite.gd` 提供统一断言基类；`tests/suites/` 按场景拆分为 `RulesTest.gd`、`BattleTest.gd`、`MapTest.gd`、`TownTest.gd`、`SaveFlowTest.gd`，各自可单独执行。`tests/FullGameTest.gd` 运行全部 suite 并追加“新游戏→城镇→MAP→存档重载→对局结算”端到端流程。`tests/TestRunner.gd` 默认跑 full，也支持 `-- --suite=rules|battle|map|town|save|full` 单独运行；headless 启动 `Main.tscn` 仍会自动跑测试并退出。
- **标题与存档**：`scenes/Title/TitleScreen.tscn` 是游戏入口（`Main.tscn` 非 headless 时跳转过去），提供新游戏、继续游戏选档、设置、退出。`autoload/SaveManager.gd` 管理最多 3 个存档槽（`user://saves/slot_N.json`）：“新游戏”自动使用首个空槽，三槽全满时只提示不覆盖；继续游戏打开 3 槽列表，按状态跳转城镇或 MAP。设置（主音量、全屏）写入 `user://settings.cfg`。新游戏初始给 20 金币与基础材料，便于直接体验城镇设施。
- **城镇**：`scenes/Town/TownScene.tscn` 包含旅馆、酒馆、铁匠铺、训练/编成四个可点击设施入口与右侧操作面板，以及“出发 · 前往地图”和“返回标题”。
  - **旅馆**：花费金币恢复角色生命并降低压力，恢复量受旅馆等级影响；可消耗金币 + 铁锈升级旅馆（最高 3 级）。
  - **酒馆**：从已解锁角色中选择 1–4 人出战队伍，编成会用于下一次出发；招募区显示当前已解锁角色与后续解锁提示。
  - **铁匠铺**：材料背包展示 5 种材料并支持分类筛选；可消耗金币/材料锻造 `rusty_dagger`（`data/equipment/rusty_dagger.tres`），并把背包装备装配到角色装备槽（槽位数来自 `HeroData.equip_slots`，共鸣效果留到 P6）。`systems/EquipmentSystem.gd` 负责锻造与装配校验。
  - **训练/编成**：角色升级消耗金币+魂屑并解锁 `unlock_level` 卡牌；技能加点消耗金币+魂屑（上限 `min(等级,3)`）；可为每个角色选择 2–4 张已解锁卡牌作为本局携带牌组（`MetaState.hero_loadouts`），出发时写入队伍牌池。
  - 城镇所有操作立即写入当前存档槽；读档恢复金币、材料、旅馆等级、角色 HP/压力/等级/技能点/携带牌组、编队与装备槽位。
- **对局状态（P1）**：`SaveManager` 的 `run` 保存地图种子/路径/已完成节点、局内金币与队伍运行时状态（HP/AP/压力/站位/牌池/盗贼金币）；进入战斗后不写存档。战斗胜利后通过 `SaveManager.commit_battle_victory()` 提交队伍状态、牌池、金币与节点完成，再回 MAP；读档可恢复完整对局状态。
- **MAP / 战斗 / 奖励流转**：`scenes/Map/MapScene.tscn` 在存档模式下隐藏“重新生成”，显示“返回城镇”可主动撤离；从存档恢复种子、路径与已完成节点。选择战斗/精英/首领节点时不覆盖 MAP 存档，而是带上下文进入 `BattleScene`；普通/精英胜利进入 `scenes/Reward/RewardScene.tscn` 领取金币与三选一卡牌（只从队伍角色已解锁卡牌中抽取，重复卡牌扩充本局牌池）后写档回 MAP，首领胜利/失败结算奖励并回城镇。非战斗节点当前直接完成并写档。战斗场景不写存档，因此战斗中退出不会覆盖上次 MAP 状态。
- **战斗内容（P3）**：`BattleScene` 按节点类型/楼层选择并缩放敌人：普通 `skeleton`、精英 `stone_golem`、Boss `ember_warden`（`data/enemies/ember_warden.tres`，含治疗/击退/混合意图）；支持站位限制、射程/目标校验、流血持续伤害、闪避一次受击、标记每层增伤、连射按技能点增加段数，并显示战斗结果面板。卡牌效果与 `docs/CARDS.md` 对齐，技能点通过 `EffectSystem` 参与伤害/护甲/金钱/标记/段数计算。
- **随机地图**：`scenes/Map/` 提供类似杀戮尖塔的分层随机地图。`MapGenerator.gd` 按种子生成 15 层节点图：起始战斗层、随机战斗/事件/商店/休息/精英层、倒数第二层休息、终点唯一首领；连线只连接相邻层且保证所有节点可达。`MapScene.tscn` 可 F6 独立预览，使用垂直滚动条浏览全部楼层，层间距固定为 `floor_spacing`（默认 110）；点击可达节点推进路径并高亮已走路线。
- **队形与距离**：我方按“后排在左、前排靠右”排列，敌方按“前排在左、后排靠右”排列，因此盗贼位于弓手右侧且更靠近敌方。距离按距中点的排位计算：前排 1、后排 2，双方相加得到实际距离。
- **F6 预览**：`HandCardInfo.tscn` 单独运行时加载示例卡并居中显示；`HandCard.tscn` 单独运行时显示原生手牌卡；`HandZone.tscn` 单独运行时铺满视口并放入 5 张手牌卡示例；`scenes/Map/MapScene.tscn` 单独运行时显示随机地图。
