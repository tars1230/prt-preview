# PRT-Preview v1.1.0 · 不开 NX / 不装 UG 也能看的 CAD 零件预览器

> 关键词：PRT 查看器 / 不开 NX 看 prt / 无需 UG 打开 prt / PRT 转 STEP /
> PRT 转 IGES / STEP 智能分组 / 钣金柜体装配树 / 审图看图纸 / 报价前快速预览

## 它解决什么问题

- 采购、销售、装配、外协、审核的人，**没有装 Siemens NX / UG**，但天天要打开别人
  发来的 `.prt` —— 老方案直接卡死。
- 工程师手上有 `.stp / .igs / .stl`，只想**快速看图 + 看清结构层次**，不想开重型 CAD。
- 要**把 `.prt` 转成中性格式**（STEP AP214 / IGES）发给 CAM、报价、或没有 NX 的同事，
  又不想手动在 NX 里一步步导出。

把 `.prt`（或 `.stp/.igs/.stl`）**右键 / 拖一下**，就完成：看图 → 智能分组 → 可整体
隐藏外壳看内部。

## v1.1 核心变化（本版重点）

**没有 UG / NX 也能用 80% 功能。**

- **转换后端抽象** `convert_backend = auto | nx | command | none`：
  NX 官方导出器不再是唯一路径。没装 NX 的人可在 `config.json` 用 `convert_command`
  模板挂任意外部转换器（CAD Exchanger / Datakit / 自建转换服务），或直接用 command
  后端。完全没有转换器时，自动降级为「纯查看 / 分组」模式，不失能。
- **中性格式直读**：`.stp / .step / .igs / .iges / .stl / .brp / .brep`
  **直接拖入即可查看 + 智能语义分组，完全不需要 NX**。
- **能力矩阵自检**：`python prt_config.py` / `prt2mayo.py --doctor` 打印
  「查看 / 转换 / 分组」三行 ✅❌ 矩阵，缺哪项、怎么补，一目了然。
- **按能力注册右键菜单**：无转换后端时不再注册无用的「转 STEP/IGES」项；
  `reg_menu.py --include-step` 可给 `.stp/.igs/.stl` 加右键（不抢默认打开方式）。
- **发布流水线**：本 Release 由 CI 自动构建 —— lint（免 OCP，秒级）+ 全量
  （装 OCP 跑真实分组）+ 打包上传。zip 即仓库唯一发布源 `PRT-Preview/`。

## 适用场景

| 场景 | 用法 |
|---|---|
| 外协/采购/销售收到 `.prt`，没装 NX | 让对方导出 `.stp`，或配 `convert_command`；直接拖入看图 + 智能分组 |
| 审图 / 看多层结构 | 智能分组装配树：外壳 / 门板 / 层板 / 框架 / 五金，整组隐藏看内部 |
| 转中性格式给 CAM / 报价 | `reg_menu`「转为 STEP (AP214)」「转为 IGES」或拖 `.prt`，缓存秒开 |
| 统一装配树给没有 NX 的团队 | 大家共用同一套语义分组结果，沟通只看截图/层级，不再各自开 NX |

## 能力矩阵

| 你能拿到什么 | 结果 | 需要 |
|---|---|---|
| `.stp/.igs/.stl` | ✅ 看 + 智能分组 | Mayo（免费开源）+ 可选 OCP |
| `.prt`（本机装 NX） | ✅ 转 STEP/IGES + 分组 | NX 官方导出器 |
| `.prt`（没装 NX） | ✅ 可接外部转换器 | `convert_backend=command` |
| 只想要轻量看图 | ✅ 只装 Mayo 即可 | — |

> 三条能力（查看 / 转换 / 分组）互相独立，缺一条**不是装失败**。
> `python prt_config.py --doctor` 会告诉你每一行是 ✅ 还是 ❌，以及怎么办。

## 安装

1. 下载本 Release 的 `PRT-Preview.zip` 解压到任意目录；
2. 装 Mayo（免费开源 3D 查看器，从其官方 GitHub Releases 下载，本包不捆绑）；
3. 运行 `install.ps1`（自动探测 / 配置 NX 或外部转换器）。

没有 NX 的机器：装好 Mayo 后把 `.stp/.igs` 直接拖进来就能用。

完整说明见包内 `README.md` 与 `docs/DESIGN.md`。

## 更新日志

- 详见 `CHANGELOG.md`；本版 [1.1.0] 含后端抽象、中性格式直读、能力矩阵、
  CI/发布流水线、原子写缓存、语义分组修正确认（`collect_entities` 去重、竖直轴/卧式判定）。

## 技术栈

Python（纯标准库） + [OCP / cadquery-ocp](https://github.com/CadQuery/cadquery)（可选，
语义分组）+ [Mayo](https://github.com/fougue/mayo)（查看）。无任何商业许可依赖。
