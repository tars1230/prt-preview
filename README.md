# PRT-Preview · 不开 NX / 不装 UG 也能用的 CAD 零件预览器

> 中文名：PRT 预览。别人给你 **UG/NX 的 .prt**，或者你自己手上只有
> **.stp / .igs / .stl** —— 右键/拖一下，就能**看图**、**转 STEP / IGES**、
> **智能分组成装配树**（外壳 / 门板 / 层板 / 框架 / 五金，一键隐藏）。
> 全程不碰 UG 的许可，也不需要装那套商业软件。

**这个仓库解决的核心问题（原版痛点的出处）：**
> 老方案高度依赖本机装了 **Siemens NX** —— 没有 UG 的人拿到项目几乎没法用。
> 现在 **NX 只是三种转换后端之一**，没有 NX 的用户也能用 80% 的功能
> （详见下方「没有 NX 怎么办」）。

| 你能拿到什么 | 结果 | 依赖 |
|---|---|---|
| `.stp` / `.igs` / `.stl` | ✅ 直接看 + 智能分组 | 只要 Mayo（免费开源）+ 可选 OCP |
| `.prt`（本机装了 NX） | ✅ 转 STEP AP214 / IGES + 分组 | NX 官方导出器 |
| `.prt`（没装 NX） | ✅ 可接任意外部转换器 | `convert_backend=command` 指到 CAD Exchanger / Datakit 等 |
| 只想看图不想装东西 | ✅ 只装 Mayo 就能用 | — |

> 查看 / 转换 / 分组三条能力**互相独立**，缺一条不是「装失败」。
> `python prt_config.py --doctor` 会打印三行能力矩阵，告诉你能用什么、缺什么、怎么补。

---

## 快速开始

**1）没有 UG / NX，只想看 .stp/.igs/.stl**（最常见，也是本仓库重做的重点）

```powershell
# 解压 Release 里的 PRT-Preview.zip 到任意目录，然后：
powershell -ExecutionPolicy Bypass -File install.ps1
# 接着随便拿一个 .stp 右键 →「智能分组查看」；或直接把 .stp 拖到 prt-preview.bat 上
```

**2）本机装了 NX**（完整版）

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -NxBase "D:\UGS\NX2.0"
```

**3）装了 NX 但版本不是 2.0**

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -NxBase "C:\Program Files\Siemens\NX2206"
```

安装脚本自动探测 NX / Mayo / OCP，找不到就不填，逐项给出可读提示，**缺哪项都不让它中断安装**。

完整安装文档见 [`PRT-Preview/README.md`](PRT-Preview/README.md)。

---

## 没有 NX 怎么办（其他人最常问的）

| 场景 | 怎么做 |
|---|---|
| 手上是 `.stp` / `.igs` / `.stl` | 直接拖进工具 → 看 + 智能分组，和 NX 用户一样。**这是最优先路径** |
| 手上是 `.prt`，没装 NX | ① 让对方导出 `.stp`；② 配 `convert_backend=command` 挂外部转换器；③ 或装 NX |
| 想给 `.stp/.igs` 也加右键菜单 | `python reg_menu.py --include-step`（只加查看/分组，不抢默认打开方式） |
| 不确定自己机器什么能力 | `python prt_config.py --doctor` 看三行矩阵 |

转换后端配置（`config.json`）：

| `convert_backend` | 行为 |
|---|---|
| `auto`（默认） | 有 NX 用 NX；没有就用 `convert_command`；都没有 → 纯查看/分组模式 |
| `nx` | 只用 NX 官方导出器 |
| `command` | 只用 `convert_command` 指定的外部命令模板（`{in}` `{out}` `{fmt}` 三个占位符） |
| `none` | 明确不转换，只处理中性格式 |

---

## 目录结构

```
PRT-Preview/          ← 完整软件包（唯一发布源，zip 由 Releases 分发）
├─ prt2mayo.py          主流程：转换(缓存) + 看图 + 分组
├─ prt_config.py        配置/探测/能力矩阵/doctor
├─ semantic_group.py    语义装配树（外壳/门板/层板/框架/五金）
├─ reg_menu.py          右键菜单（按能力注册，支持 --include-step）
├─ install.ps1          / uninstall.ps1
├─ docs/DESIGN.md       设计说明
├─ tests/               便携回归测试（自包含，无 NX/许可也能跑）
└─ scripts/             只读分析工具
.github/workflows/ci.yml   CI：lint(免OCP) + 全量(装OCP) + 打 tag 自动发 Release
```

---

## 更新日志

见 [`CHANGELOG.md`](CHANGELOG.md)。当前版本：见 [`VERSION`](VERSION)。

## 许可证

MIT，见 [`LICENSE`](LICENSE)。Mayo 等第三方组件按各自许可分发，详见包内文档。
