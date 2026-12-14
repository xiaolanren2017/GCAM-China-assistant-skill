#GCAM China assistant skill

一个 ** AI Skill**（`SKILL.md` + `references/` + `scripts/`），用于辅助 GCAM-China v8 工作区的配置修改、情景编写、模型运行和失败诊断。

面向两类用户：
- **新手用户**：30 分钟快速跑通 Reference、看懂术语、使用现成情景配方
- **进阶用户**：用脚本自动检测版本、校准基准年参数、批量运行多情景、求解失败定位

> ⚠️ 本 Skill 只操作 GCAM 的**配置层**（`exe/configuration.xml`、情景组件 XML、`input/policy/`、`input/extra/`），**不修改 gcamdata 数据系统，不修改 C++ 源代码**。

---

## 快速安装

### 方式 A：项目本地安装（推荐，与工作区绑定）

把整个目录放到你的 GCAM-China 工作区根目录下：

```
<你的工作区>/.trae/skills/gcam-china-assistant/
```

TRAE 启动时自动发现。

### 方式 B：全局安装（跨工作区复用）

```powershell
cd <你的工作区>
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\install-global.ps1
```

安装到 `%USERPROFILE%\.trae-cn\skills\gcam-china-assistant\`，任意工作区都能用。

### 方式 C：一键打包

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\export-skill.ps1
```

在工作区根目录生成 `gcam-china-assistant.skill`（zip 包），可分享给他人。

---

## 新工作区三步初始化

换到一台新机器或新 GCAM 版本，跑完这三步让知识库与工作区对齐：

```powershell
# 1. 指纹检测（退出码 0=OK，2=版本不同）
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\detect-version.ps1

# 2. 刷新自动事实（重新生成 references/auto-facts.md 和 version-fingerprint.json）
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\refresh-facts.ps1

# 3. 验证当前 configuration.xml 没有硬伤
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\validate-config.ps1
```

---

## 目录结构

```
gcam-china-assistant/
├── SKILL.md                          # AI 助手的行为规范（必读）
├── README.md                         # 本文件
├── references/
│   ├── auto-facts.md                 # 【自动生成】当前工作区实测事实
│   ├── version-fingerprint.json      # 【自动生成】版本指纹 JSON
│   ├── workspace-map.md              # 工作区组件清单与路径地图
│   ├── config-and-scenarios.md       # configuration.xml 全部字段详解
│   ├── regions-and-naming.md         # 省份代码、电网区域、部门与技术命名
│   ├── run-and-diagnose.md           # 运行日志解读、失败签名表、求解器调参
│   ├── cookbook.md                   # R1-R10 可复制情景配方（快速试跑 / SSP切换 / 碳税 / 净零 …）
│   ├── quickstart.md                 # 30 分钟上手指南
│   ├── glossary.md                   # 术语表
│   ├── public-references.md          # 公开参考优先查找顺序（P0-P5）与来源清单
│   ├── migration.md                   # 迁移 / 换电脑步骤
│   ├── versioning.md                 # 版本差异核对与文档更新流程
│   ├── sources.md                    # 参考来源
│   ├── core-gcam-v8.2/               # 从 JGCRI/gcam-doc v8.2 下载的核心 GCAM 文档
│   │   ├── user-guide.md
│   │   ├── policies.md
│   │   ├── policies_examples.md
│   │   ├── solver.md
│   │   ├── details_inputs.md
│   │   ├── inputs_supply.md
│   │   ├── inputs_demand.md
│   │   ├── overview.md
│   │   ├── ssp.md
│   │   ├── choice.md
│   │   ├── data-system.md
│   │   └── common_assumptions.md
│   └── manual/                       # 补充 PDF 手册
│       ├── GCAM-China-v8-documentation-paper.pdf
│       └── GCAM-China-community-guideline_English.pdf
└── scripts/
    ├── detect-version.ps1            # 检测工作区版本指纹
    ├── refresh-facts.ps1             # 重新生成 auto-facts.md
    ├── validate-config.ps1           # 校验 configuration.xml 和 ScenarioComponents
    ├── run-gcam.ps1                  # 封装 gcam.exe 运行（含预校验 + 诊断）
    ├── diagnose-log.ps1              # 运行日志自动诊断
    ├── install-global.ps1            # 安装到全局 skill 目录
    └── export-skill.ps1              # 打包为 .skill 分享文件
```

---

## 情景编写黄金规则

1. **不直接改原始组件** → 复制到 `input/policy/` 或 `input/extra/`
2. **覆盖文件保持完整外壳**：`<scenario><world><region name="XX">…</region></world></scenario>`
3. **一次只改一个参数或一组紧密相关参数**
4. **后加载覆盖先加载** → override XML 放在 ScenarioComponents 末尾
5. **改之前先 XML 校验**：`[xml](Get-Content configuration.xml -Raw) | Out-Null`
6. **cal_broyden_config.xml 里有未转义 `&&`**，严格 XML 工具会报错，这是 GCAM 已知怪癖，**不要"修"它**

---

## 版本兼容性

| 技能版本 | 已验证 GCAM-China | 核心 GCAM |
|---|---|---|
| 1.0 | v8 (基于 GCAM 8.2) | 8.2 |

换到 GCAM 8.3/9.0 等大版本时：
1. 跑 `detect-version.ps1` 会退出码 2
2. 按 `references/versioning.md` 流程更新文档
3. 重新下载对应 tag 的 `JGCRI/gcam-doc` 文档放入 `references/core-gcam-v8.x/`

---

## License

本 Skill 脚本和手写文档采用 **MIT License**。  
`references/core-gcam-v8.2/*.md` 原始来源为 [JGCRI/gcam-doc](https://github.com/JGCRI/gcam-doc) v8.2 分支，遵循其仓库许可（请查看原仓库 LICENSE 文件）。  
`references/manual/*.pdf` 为公开可获取的论文/社区指南，版权归原作者所有。
