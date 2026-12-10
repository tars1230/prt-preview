# 更新日志

本仓库变更记录（Keep a Changelog 风格）。版本号见 `VERSION`。

## [1.1.0] - 2026-12-10

### 新增

- **没有 UG/NX 也能用（解决本仓库最大痛点）**：新 `convert_backend` 抽象
  （`auto | nx | command | none`）。NX 官方导出器不再是唯一转换路径，用户可在
  `config.json` 里用 `convert_command` 模板挂任意外部转换器（CAD Exchanger /
  Datakit / 自建服务等）。完全没有转换器时，工具降级为「纯查看/分组」模式。
- **直接处理中性格式**：`.stp/.step/.igs/.iges/.stl/.brp/.brep` 现在可直接
  拖入查看和智能分组，**完全不需要 NX**。没有 UG 的同事拿到 STEP 也能用同一套
  智能装配树。
- **能力矩阵自检**：`prt2mayo.py --doctor` / `prt_config.py` 现在输出
  「查看 / 转换 / 分组」三行能力矩阵，并给出对应可用路径；新增 `--print-mode`
  供安装脚本按后端注册菜单。
- **按能力生成右键菜单**：无转换后端时不注册无用的「转 STEP/IGES」项；可选
  `reg_menu.py --include-step` 为 `.stp/.step/.igs/.iges/.stl` 注册附加菜单
  （查看 + 智能分组），不抢默认打开方式。
- **CI 与发布流水线**：`.github/workflows/ci.yml` —— lint（免 OCP，秒级）+
  全量（装 OCP 跑真分组）+ 打 `v*` tag 自动把 `PRT-Preview/` 打成 zip 并上传
  GitHub Releases（草稿）。发布产物不再进 git。

### 变更

- 仓库结构收敛：删除仓库内的 `PRT-Preview.zip` 与根目录平铺副本，`PRT-Preview/`
  成为唯一发布源；zip 改由 GitHub Releases 分发。
- `config.example.json` 新增 `convert_backend` / `convert_command` /
  `convert_timeout` 三个键及逐项说明。
- `install.ps1` 新增 `-IncludeStep` / `-ConvertBackend` / `-ConvertCommand` 参数；
  配置写入后按后端注册菜单；结尾提示改为引导能力矩阵。
- `tests/test_release.py`：支持 `PRT_PREVIEW_ALLOW_NO_OCP=1`，CI 免 OCP 任务
  不再把「缺少 OCP」误判为失败。

### 修复

- `prt2mayo.py` 缓存改为原子写（`.partial_<pid>` + `os.replace`），进程被杀不再
  留下会被误当成有效缓存的半成品。
- `semantic_group.py` 新增 `collect_entities()`（`IsSame` 去重）：多 free-shape
  STEP、实体旁的独立钣金壳、裸曲面都不再漏掉或重复收进树。
- 竖直轴判定：细长只加 1 分、无层板/立板证据保持 Z，横置设备不再转成立式；
  卧式判定改为 `max(W,D) > 1.5H`。
- 曲面几何置信度按 `SHELL/FACE` 统一降级，不再对纯曲面误报体积。
- `install.ps1`：右键菜单与自检改走 **OCP 兼容校验过的解释器**，避免 PATH 上
  无 OCP 的 Python 让「智能分组」静默退化。

---

## [1.0.0] - 2026-11-16

首个可分发版本：右键查看 .prt、转 STEP AP214/IGES、智能语义分组、缓存、
安装/卸载脚本、发布回归测试。
