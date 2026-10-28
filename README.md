# 余烬不熄：薇洛强化

《饥荒联机版》薇洛服务器强化模组，作者：伏辰乄。

当前开发版本：`0.6.0`

## 主要功能

- 24 个技能点，可点满技能树并兼容暗影与月亮双修
- 打火机与伯尼耐久保护和自动恢复
- 伯尼、燃烧、自燃术、月火与影火强化
- 可配置的余烬掉落与自动吸取
- 原生单格专属余烬槽，仅存放余烬并支持无限堆叠
- 永燃之心狂暴形态
- 所有主要强化均可在世界模组设置中独立配置
- 0.5.0 将配置拆分为 9 个分区、120 个功能开关与独立数值项

## 目录说明

- `modmain.lua`：启动引导与模块装配（薄入口）
- `modinfo.lua`：模组信息与配置选项
- `scripts/core`：基础设施（patch 注册与生命周期守卫）
- `scripts/features`：按功能域划分的可组合安装器
- `scripts/components`：余烬储存、永燃之心等服务端组件
- `scripts/prefabs`：网络实体与特效预制体
- `scripts/widgets`：专属余烬槽界面
- `tests`：静态与逻辑回归测试
- `tools/release_gate.py`：发布门禁（测试、版本一致性、回归清单存在性）

## 本地安装

将仓库内容复制到：

```text
Don't Starve Together/mods/ember_never_fades
```

随后在创建世界的服务器模组页面启用并配置。

请勿同时启用本地开发版和 Steam 创意工坊版。

## 测试

测试使用 Python、pytest 与 lupa：

```powershell
python -m pytest -q
```

## 发布

Steam 创意工坊发布目录的根部必须直接包含 `modinfo.lua`、`modmain.lua`、图标文件及 `scripts` 文件夹。测试缓存、开发文档和压缩包不应上传。

发布前可执行：

```powershell
python tools/release_gate.py --repo . --release ../outputs/ember_never_fades_0_6_0_release
```
